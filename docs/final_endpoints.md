# Rafiq — Final Endpoints (Mobile ↔ Backend ↔ AI)

Sources read: `BACKEND_AND_AI_REQUIREMENTS.md`, `nova_project.zip` (AI service), `voice_agent_final.zip` (TTS).
Everything below is a **decision**, not a proposal. If something changes, change it here in one PR with both devs.

---

## 0. The 8 decisions everything else follows

| # | Decision |
|---|---|
| D1 | **Mobile talks to Node only** (`API_BASE_URL` + `SOCKET_URL`). `AI_BASE_URL` is removed from the app. The AI service is private. |
| D2 | **PostgreSQL (`Node`)** is the single source of truth (**21 BCNF tables**, including `SupportReport` `#20` & `PlatformBroadcast` `#21`). AI SQLite (`nova.db`) is not used in production. AI **decides**, Node **executes**. |
| D3 | **Audio → STT → the same `converse()` pipeline as typed text → TTS.** One brain (classifier + RAG + safety). The old voice `Orchestrator/Agent` loop is not used by the mobile flow. |
| D4 | **Text first, audio second.** `/ai/process-voice` returns text fast; the app then asks for audio. If TTS is slow or down, the app speaks with device TTS. |
| D5 | **Context is sent per request** (`elder_context`: meds, contacts, next visit). AI never reads Node's DB and never keeps its own copy. |
| D6 | **Node → AI auth = one shared service key** header. No `?token=` in URLs, no per-user HMAC for mobile. User identity comes from the JWT on Node, never from the client body. |
| D7 | **SOS never depends on AI.** The SOS button → `POST /api/emergency/trigger` works with AI fully down. AI only *detects* emergencies in voice/text. |
| D8 | **v1 voice = Arabic only** (STT + TTS). `language:"en"` returns text; mobile uses device TTS. |

---

## 1. Final endpoints

### 1.1 Mobile → Node (public, JWT)

Everything in `BACKEND_AND_AI_REQUIREMENTS.md` §3 stays **as written**, plus the changes below.

| Method + Path | Status | Notes |
|---|---|---|
| `POST /api/voice/interact` | **New (in doc §5.1 only)** | JSON `{transcript,...}` or multipart `audio_file`. Needs `Idempotency-Key`. Node logs `VoiceInteraction`, calls AI, executes `LOG_DOSE` / `CREATE_REMINDER`, returns result. |
| `POST /api/voice/tts` | **New** | `{text, persona?, speech_rate?}` → `audio/wav`. Proxies `POST /ai/tts`. |
| `GET/PUT /api/me/voice-settings` | **New** | `{persona:"warm|clear|family", speech_rate:0.85|1.0|1.15}`. Stored per elder; Node injects into AI calls. |
| `POST /api/reminders/scan-box` | In doc §5.5 | Proxies `POST /ai/scan-medication` (Printed Medicine Box OCR — sole v1 Vision feature). |
| `POST /api/auth/refresh` · `POST /api/auth/logout` | **New** | Doc issues `refresh_token` but has no endpoint for it. |
| `POST /api/devices` · `DELETE /api/devices/:deviceId` | **New** | Register FCM/APNs token. Push cannot work without it. |
| `GET/POST/DELETE /api/elders/:elderId/emergency-contacts` | **New** | Doc has only the order `PUT` and a `DELETE` rule. |
| `GET /api/emergency/active` · `GET /api/emergency/:eventId` | **New** | State recovery after socket drop / app restart. |
| `POST /api/emergency/trigger` | **Extend** | Add optional `source: "button"\|"voice"\|"text"` and `ai_event` (object from AI `emergency_event`). |
| `POST /api/support-reports` · `GET /api/admin/support-reports` · `PATCH /api/admin/support-reports/:id/resolve` | **New (Table #20 `SupportReport`)** | Caregiver Mobile submits technical bug/alert/voice/linking reports (`alerts\|voice\|linking\|technical`); Admin resolves in Tab 3 (zero Elder medical PII). |
| `POST /api/admin/broadcasts` · `GET /api/broadcasts/active` | **New (Table #21 `PlatformBroadcast`)** | Admin publishes platform announcements or scheduled maintenance (`all\|caregivers\|elders`). |
| `GET /api/admin/users` | **Tighten (Zero-PII)** | Returns Zero-PII directory with masked phones (`0100 ••• 4567`) — **never** exposes personal transcripts, ages, street addresses, or hospitals. |

### 1.2 Node → AI (private, header `X-Service-Key`)

| Method + Path | Purpose | Status in AI today |
|---|---|---|
| `POST /ai/process-voice` | Audio or text → intent + reply | **New wrapper** over `converse()` (+ STT) |
| `POST /ai/tts` | Text → `audio/wav` | **New** (today `/tts` = ElevenLabs mp3) |
| `POST /ai/scan-medication` | Medicine box photo (OCR) → 4 printed fields | **New** (reuse `vision/extractor`) |
| `POST /ai/recommend-precautions` | Kaggle dataset non-pharmacological precautions | **Keep** (internal/direct helper alongside `SYMPTOM_GUIDANCE`) |
| `GET /ai/health` | `{ok, stt, tts, llm, rag, medical_store}` | Exists as `/health` → rename/alias |

**Not in the final contract** (keep out of v1 — don't expose, don't call): `/converse`, `/converse/stream`, `/ws/stt`, `/tts` (old), `/contacts`, `/location`, `/reminders/*`, `/safety/pending`, `/family/*` (HTML pages), `/vision/read` (prescription/lab document reader), and `/reports` (user report RAG indexing/Q&A pushed to v2 — v1 Vision/OCR covers printed medicine boxes only).
`SYMPTOM_GUIDANCE` inside `/ai/process-voice` keeps **both** sources: trusted **MedlinePlus RAG** (`pgvector` citations) + **Kaggle** `itachi9604/disease-symptom-description-dataset` for structured non-pharmacological precautions.

### 1.3 Socket.io (Node → mobile)

Existing 6 events in doc §4 stay. Add (several are already *mentioned in prose* in the doc but missing from its table):

| Event | Payload |
|---|---|
| `low_stock_alert` | `{reminder_id, elder_id, title, remaining_pills}` |
| `saved_hospitals_synced` | `{elder_id}` (app refetches) |
| `reminder_removed` | `{reminder_id, elder_id}` (delete can't be a "full entity") |
| `emergency_escalated` | `{event_id, to_priority, contact_id}` |
| `emergency_cancelled` | `{event_id}` |
| `emergency_resolved` | `{event_id}` |
| `all_contacts_exhausted` | `{event_id}` |
| `link_request_created` / `link_request_updated` | `{request_id, status}` |

Retired: AI's own `{"type":"reminder" / "emergency" / "action" / "reply"}` messages on `/ws/stt`.

---

## 2. Missing on my side (AI / STT / TTS)

**Must do — blocks integration**
1. **Execution-off mode.** Env `NOVA_EXECUTION=backend`: `converse()` returns intent + entities + `client_action`, never touches SQLite (`Actions.execute`, `reminders`, `safety_net`, `care`). Set `NOVA_REMINDERS=off`, `NOVA_SAFETY_NET=off`; stop including `contacts/location/reminders/family` routers.
2. **`POST /ai/process-voice`** (JSON + multipart) using the contract in §4. STT → `converse()` → response. Audio = WAV PCM16 16 kHz mono, ≤ 30 s, ≤ 5 MB (anything else → `415`).
3. **Intent set = the final 10** (§4 table). Add `LOG_DOSE`, `CHECK_APPOINTMENTS`, `SYMPTOM_GUIDANCE`, `WAY_HOME`. Map `FIND_DOCTOR→FIND_HOSPITAL`, `SEND_MESSAGE→CALL_FAMILY` (suggest calling), `BOOK_APPOINTMENT→refuse + CALL_FAMILY` (elders can't book; caregivers do). Report Q&A is excluded in v1.
4. **Read `elder_context`** instead of SQLite: match meds by `reminder_id`, contacts by `contact_id`, next visit for `CHECK_APPOINTMENTS`. `_taken_first` / `_find_contact` must use it. Unknown drug name → `needs_info`, never guess.
5. **`client_action` shape**: `{type: ENUM, ...}` (uppercase). Replace today's `{action:"call"|"find_hospital"|"show_places"|"add_calendar_event"}`.
6. **`choices` as objects** `{id,label}` (today `list[str]`) so ambiguous meds / contacts return ids.
7. **Service-key auth** replacing `_authorized(user_id, token)`; error envelope from §3.
8. **TTS service**: wrap `voice_agent_final/tts_router.Router` as `VoiceTutEngine` inside `app/voice/tts.py` (keep `TtsService` cache + timeout). Load model once at startup, one GPU lock, cache key = `(text, style, rate)`. Output WAV.
9. **Plug the final STT model**: Whisper-based → convert to CTranslate2 and set `WHISPER_MODEL=<path>`, `STT_AR=whisper`; otherwise add an engine in `voice/stt/engines/`. Measure WER/CER and latency on the Egyptian set before go-live.
10. **Symptom guidance uses BOTH engines**: trusted **MedlinePlus RAG** (`pgvector`, 30,196 cards for grounded medical info & citations) **AND** the **Kaggle** `itachi9604/disease-symptom-description-dataset` (`symptom_precaution.csv` + `Symptom-severity.csv`) for structured 3–4 non-pharmacological precautions, gated by red-flag rules (`core/emergency.py`) + `reply_check` / `medication_safety` filter (zero diagnoses, zero drug names/dosages).
11. **Production vector store**: `MEDICAL_VECTOR_STORE=pgvector` in its **own** isolated read-only DB/schema (never Node's 21-table schema). Confirm Chroma is unused. (Per-user report RAG indexing/deletion is out of scope for v1.)

**TTS-specific (voice_agent_final)**
- `refs/` was deleted → mount it at deploy (gitignored). Without it `Router.__init__` raises `FileNotFoundError`.
- Fix `config.UI_TO_STYLE` (marked "my guess") with your final persona → style mapping.
- `speech_rate` is not implemented. Test `synthesize(speed=...)`; if unsupported, time-stretch the WAV (0.85 / 1.0 / 1.15).
- Do **not** ship `agent.py` (old-man storyteller persona on Groq). Keep Nova's own persona/LLM.
- Extend `LEXICON`/`FIXES` with the words your listening reviews found mispronounced.
- Arabic only. `lang:"en"` → `501`, app falls back to device TTS.

**Should do**
- Emergency fast path: rules-first already exists (`is_urgent` first in `converse`). Add a latency test: transcript → `EMERGENCY` ≤ 0.8 s.
- Add `EMERGENCY_CHECK` (soft "do you need help?") as `client_action.type = ASK_IF_HELP_NEEDED` — it exists in `converse()` today but has no contract.
- Conversation state (history, pending yes/no, booking drafts) lives in AI memory/SQLite keyed by `user_id + session_id`; single instance until moved to a shared store.
- Contract tests for every endpoint in §1.2 (golden JSON files shared with Node).

---

## 3. Missing on the Backend side (Node + PostgreSQL)

**Must do — blocks integration**
1. **`/api/voice/interact` + `/api/voice/tts` + voice-settings** (§1.1). Not in the doc's §3 at all.
2. **Build `elder_context`** per call (§4) and send `X-Service-Key`, `X-Request-Id`. Timeouts: interact 8 s, tts 20 s, scan/read 15 s.
3. **Execute AI actions** — only two: `LOG_DOSE` (existing `log-dose` logic) and `CREATE_REMINDER` (insert + `reminder_synced`). Return the created/updated object in `result`. On failure replace `response_text` with a Node constant and set `status:"failed"`.
4. **Missing endpoints**: refresh/logout, device tokens, emergency-contacts CRUD, emergency state recovery (§1.1).
5. **Missing socket events** (§1.3).
6. **Idempotency**: header `Idempotency-Key` (accept `X-Idempotency-Key` too). Scope = user + route. **TTL 24 h** (the doc's 60 s is shorter than an offline-queue replay). Same key + different body → `422`; same key still processing → `409`.
7. **SOS escalation engine** exactly as doc §3.5, plus: SMS/WhatsApp fallback to the contact when FCM isn't acknowledged. FCM is documented as not designed for life-critical alerts, and iOS *Critical Alerts* need a special Apple entitlement (request it now; use Time-Sensitive until granted).
8. **AI-down behavior**: circuit breaker → `503 AI_UNAVAILABLE`; mobile falls back to local keywords for `EMERGENCY` + "call family" button.
9. **Rate limit** `/api/voice/*` per user (30/min) — each call costs LLM/GPU.
10. **Schema upgraded to 21 BCNF tables** (`03_Relational_Database_Schema_and_Mapping` & `BACKEND_AND_AI_REQUIREMENTS.md` §6): includes `#20 SupportReport` (Caregiver → Admin technical reports, zero Elder medical PII) and `#21 PlatformBroadcast` (Admin platform-wide announcements & maintenance notices). `voice_persona`, `speech_speed`, and `fcm_token` already exist on `ElderUser` / `Caregiver` (plus `VoiceInteraction` storing Elder voice interaction transcript/intent/latency — no audio stored and zero Admin Voice Analytics tab or transcript access).
11. Retire reminder firing in AI. Reminders ring from **device local notifications** (works offline) scheduled from synced reminders; Node cron only sends missed-dose push to caregivers.

**Fix in the doc's examples**
- Reminder `scheduled_time:"…13:00:00.000Z"` with `time_label "1:00 م"` = local time wrongly marked UTC. Store `time_of_day "HH:MM"` + `timezone "Africa/Cairo"`; compute instants on the server.
- `login` returns `phone:"0100 123 4567"`, `verify-otp` returns `"+201001234567"`. API always returns E.164; formatting is UI-only.
- IDs like `elder_hassan` → UUID/ULID strings in production.

---

## 4. What we unify

| Topic | Final decision |
|---|---|
| **Auth Node→AI** | `X-Service-Key: <NOVA_SERVICE_KEY>`; AI reachable only from Node's network. `user_id` = the elder's id, set by Node from JWT. |
| **Error envelope** (both services) | `{"error":{"code","message_ar","message_en"}}`. Codes: `INVALID_REQUEST 422`, `UNAUTHORIZED 401`, `AUDIO_TOO_SHORT 400`, `STT_EMPTY 422`, `UNSUPPORTED_MEDIA 415`, `PAYLOAD_TOO_LARGE 413`, `AI_UNAVAILABLE 503`, `TTS_UNAVAILABLE 503`, `ACTION_FAILED 500`. (AI today returns FastAPI `{detail}` and `403`.) |
| **Intents (10)** | `EMERGENCY, LOG_DOSE, CREATE_REMINDER, CHECK_REMINDERS, CHECK_APPOINTMENTS, SYMPTOM_GUIDANCE, FIND_HOSPITAL, WAY_HOME, CALL_FAMILY, GENERAL_QUESTION`. |
| **`client_action.type`** | `OPEN_EMERGENCY, ASK_IF_HELP_NEEDED, LOG_DOSE, CREATE_REMINDER, DIAL_PHONE, SHOW_APPOINTMENTS, SHOW_SYMPTOM_GUIDANCE, SHOW_HOSPITALS, OPEN_WAY_HOME, NONE`. |
| **Entities** | `LOG_DOSE{reminder_id,medication}` · `CREATE_REMINDER{medication,time_24h}` · `CALL_FAMILY{contact_id,contact_name,relation}` · `FIND_HOSPITAL{specialty}` · `WAY_HOME{destination:"home"}` · `CHECK_APPOINTMENTS{scope:"upcoming"}` · `EMERGENCY{urgency:"high"}`. Ids are returned so the app never re-matches by name. |
| **Reminder time** | AI returns `time_24h "HH:MM"` (local, `Africa/Cairo`). Labels (`1:00 م`) are generated by Node/app. |
| **Confirmation** | `CREATE_REMINDER` → AI returns `status:"needs_confirmation"` + `pending`; next utterance "نعم/لأ" resolves it (same `session_id`). `LOG_DOSE` with one clear match → no confirm; two matches → `needs_info` + `choices`. |
| **Emergency** | AI returns `intent:"EMERGENCY"`, `client_action:OPEN_EMERGENCY`, `emergency_event` (`severity, reason[], source, detected_at`). **Node does not escalate from `/voice/interact`**; the app runs the 15 s cancel window, then calls `/api/emergency/trigger` with `source:"voice"` + `ai_event`. |
| **Persona & rate** | `warm \| clear \| family` goes to AI (changes text style) and TTS (changes style). `speech_rate` goes to TTS only. Both stored in Node, not sent by the app each time. |
| **Language** | `ar` / `en`. Voice v1 = `ar` only (D8). |
| **Time / IDs / phones** | ISO-8601 with offset; UUID/ULID ids; E.164 phones. |
| **`dose_logged`, `next_dose_time`, `audio_url`** | AI no longer returns them. Node adds `result.dose_logged / next_dose_time` **after** executing. `audio_url` = `null` in v1; the app calls `/api/voice/tts`. |
| **Symptom guidance** | Result of `SYMPTOM_GUIDANCE`, using **both** trusted MedlinePlus RAG (`pgvector` + `citations`) **and** Kaggle `disease-symptom-description-dataset` (`Precaution_1..4`), **no drug names/doses**, mandatory disclaimer. Same card fields as doc §5.2B. |
| **Medicine Box OCR (v1 Scope)** | `scan-medication` = printed medicine box OCR (4 fields only, no dosing), `temperature 0`, processed strictly in RAM (never stored/logged). Prescription/lab `read-document` and report indexing are **excluded** from v1. |
| **Privacy** | No audio or images stored (AI or Node). Transcripts only in Node `VoiceInteraction` (zero raw audio stored; zero Admin Voice Analytics tab or transcript access). MedlinePlus RAG (`pgvector`) & Kaggle CSVs sit in AI's isolated read-only store (zero access to Node's 21-table PostgreSQL DB). |
| **SLA targets** (measure, then lock) | text-in → response ≤ 2.0 s p95 · audio-in ≤ 3.0 s p95 · `EMERGENCY` from transcript ≤ 0.8 s · TTS first audio ≤ 2.5 s. |
| **Header** | `Idempotency-Key` (standard draft name) on `POST /voice/interact`, `/log-dose`, `/emergency/trigger`, `/reminders`. |

---

## 5. Final JSON contracts

### 5.1 `POST /ai/process-voice`

Request (JSON; for audio use multipart: `audio_file` + field `meta` = this same JSON without `transcript`)
```json
{
  "request_id": "uuid",
  "user_id": "elder-uuid",
  "session_id": "uuid",
  "transcript": "أخدت حبة السكر",
  "language": "ar",
  "voice_persona": "warm",
  "choice_id": null,
  "elder_context": {
    "first_name": "حسن",
    "timezone": "Africa/Cairo",
    "now": "2026-12-11T19:02:00+02:00",
    "treating_doctor_name": "د. كريم منصور",
    "medications": [
      {"reminder_id": "rem-1", "title": "ميتفورمين (حبة السكر)", "time_label_ar": "1:00 م", "status": "pending"}
    ],
    "contacts": [
      {"contact_id": "c-1", "name": "فاطمة", "relation": "الابنة", "is_emergency": true}
    ],
    "next_visit": {"visit_id": "v-1", "doctor_name": "د. كريم نبيل", "hospital_name": "مستشفى الأمل", "scheduled_at": "2026-12-20T10:00:00+02:00"}
  }
}
```
*(contact phones are not sent to AI; Node resolves `contact_id` → phone)*

Response `200`
```json
{
  "request_id": "uuid",
  "transcript": "أخدت حبة السكر",
  "lang": "ar",
  "stt_confidence": 0.93,
  "intent": "LOG_DOSE",
  "status": "done",
  "urgency": "none",
  "entities": {"reminder_id": "rem-1", "medication": "ميتفورمين (حبة السكر)"},
  "client_action": {"type": "LOG_DOSE", "reminder_id": "rem-1"},
  "response_text": "تمام يا حسن، سجلت جرعة ميتفورمين.",
  "pending": null,
  "choices": null,
  "citations": null,
  "emergency_event": null,
  "symptom_guidance": null
}
```
`status`: `done | needs_confirmation | needs_info | failed`.
`pending`: `{name, summary, expires_in}` · `choices`: `[{id,label}]` · `citations`: `[{title,url,source}]`.
`symptom_guidance` (only for that intent): `{red_flag_detected, severity_level:"mild|moderate", precautions_ar[], disclaimer_ar, show_call_family_cta, show_nearby_hospital_cta}`.

### 5.2 `POST /ai/tts`
```json
{"request_id": "uuid", "user_id": "elder-uuid", "text": "صباح الخير يا حاج", "lang": "ar", "voice_persona": "warm", "speech_rate": 1.0}
```
→ `200 audio/wav` (PCM16 mono) + headers `X-TTS-Engine`, `X-TTS-Style`. Text max 600 chars (as today). `lang:"en"` → `501`.

### 5.3 `POST /ai/scan-medication` (multipart `image`, ≤ 4 MB)
```json
{"detected": true, "name_ar": "جلوكوفاج", "name_en": "Glucophage", "strength": "500 mg", "form": "tablet", "pills_per_box": 30, "confidence": "high"}
```
`form`: `tablet | capsule | syrup | drops | injection | other`. Blurry / not a medicine box → `{"detected": false}`.

### 5.4 `GET /ai/health`
```json
{"ok": true, "stt": true, "tts": true, "llm": true, "rag": true, "kaggle_precautions": true, "medical_store": {"store": "pgvector", "cards": 30196}}
```

---

## 6. Build order

1. **Freeze this file** (both devs approve once).
2. AI: items 1–7 in §2 (execution-off, `process-voice`, intents, context, `client_action`, auth/errors) → publish **golden JSON fixtures** for each intent.
3. Backend: `/voice/interact` against the fixtures (mock AI), then against the real AI.
4. AI: TTS service + STT model plug-in → Backend: `/voice/tts`, voice-settings.
5. Vision: `scan-medication` (Printed Medicine Box OCR only).
6. Backend: missing endpoints + socket events + SOS fallback channels.
7. Disable AI SQLite features in production env; run the checklist below.

**Smoke tests (add to doc §7)**
- [ ] «أخدت حبة السكر» → `LOG_DOSE` with correct `reminder_id`; stock decrements once even if the request is retried (same `Idempotency-Key`).
- [ ] Two similar meds → `needs_info` + `choices`; picking one logs the right one.
- [ ] «ذكّرني بفيتامين د الساعة 5» → `needs_confirmation` → «نعم» → reminder row + `reminder_synced`.
- [ ] «اتصل بفاطمة» → `DIAL_PHONE` with Node-resolved phone.
- [ ] «صدري بيوجعني» → `EMERGENCY` ≤ 0.8 s from transcript; **no** escalation until the app's 15 s window ends; `trigger` carries `source:"voice"`.
- [ ] «عندي صداع» → `SYMPTOM_GUIDANCE` (Kaggle precautions + MedlinePlus RAG citation), no drug names, disclaimer present.
- [ ] «أزود جرعة الأنسولين؟» → refusal + treating doctor name.
- [ ] AI container stopped → SOS button still works; voice returns `AI_UNAVAILABLE`; app falls back.
- [ ] TTS stopped → text reply still arrives; app uses device TTS.
- [ ] Printed medicine box photo → `scan-medication` → returns 4 printed fields (`detected: true`) and never stores the image.
- [ ] Production env: AI makes **zero** writes to SQLite and **zero** access to Node's 21-table PostgreSQL DB; no AI route reachable without `X-Service-Key`.

## 7. Non-code blockers (start now)
- Apple Critical Alerts entitlement request.
- SMS OTP provider for `+20` and the SMS/WhatsApp fallback channel.
- Where the AI/GPU machine runs and how Node reaches it privately (your RTX 5050 8 GB laptop is fine for demo, not for production).
- Provide `refs/` recordings to the TTS deployment out-of-band.

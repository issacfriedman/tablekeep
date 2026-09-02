# Tablekeep

Tablekeep is a local-first iPhone recipe-card scanner and cooking companion built with SwiftUI, SwiftData, VisionKit, PhotosUI, SafariServices, and UserNotifications.

## Run

Open `Tablekeep.xcodeproj`, choose the `Tablekeep` scheme, and run on an iOS 17+ simulator or device. Camera scanning requires a physical iPhone; photo import and all library, editing, matching, scaling, and cooking flows work in Simulator.

## AI setup

In the app, open **Settings → AI intelligence**, enter an OpenAI API key, and choose a multimodal Responses API model. The key is stored in Keychain and is never bundled with the app.

Recipe scanning sends only the selected images directly to the configured AI model. There is no local-OCR extraction fallback. The model transcribes the cards, builds the structured recipe, estimates nutrition when the evidence is sufficient, explains uncertain interpretations, and suggests ingredient substitutions with kosher and allergen notes. If extraction fails, the original images remain in a local draft for retry.

The same key powers optional GPT Image recipe covers and conversational recipe discovery. On the first AI search, Tablekeep creates embeddings for saved recipes and stores those vectors locally in SwiftData. Later searches use local cosine retrieval to shortlist the recipe box, then AI interprets constraints and explains the ranking. Edited recipes are automatically re-indexed on the next search. The same natural-language request also searches kosher.com for additional attributed source links; Tablekeep does not copy or vectorize kosher.com’s catalog. Image generation can incur an additional API charge and always requires confirmation.

Every saved recipe also has a cooking assistant. Typed answers stream into the conversation and render Markdown as formatted text rather than exposed syntax. GPT Live opens a dedicated two-way voice screen: microphone audio is streamed to OpenAI Realtime, the model greets the cook and speaks back, the user can interrupt naturally, and GPT Live Transcribe provides captions. The animated voice object reacts separately to microphone and model-audio levels, while the screen exposes connection failures and the active output route instead of failing silently. The assistant receives the structured recipe, uncertain extraction notes, nutrition estimate, and saved substitutions as context. Typed and live transcripts are saved locally with that recipe, can be cleared independently, and never modify the original recipe automatically.

For production distribution, replace direct bring-your-own-key requests with the controlled backend described by the PRD.

## iCloud

Private CloudKit sync can be enabled in a Release build and takes effect after relaunch. A paid Apple Developer team and the `iCloud.com.issacfriedman.tablekeep` container are required. Personal Team Debug builds use local storage so they can install on a physical iPhone without an iCloud provisioning profile.

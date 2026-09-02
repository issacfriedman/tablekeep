# Product Requirements Document: Recipe Card Scanner for iOS

**Status:** Initial Draft  
**Platform:** Native iOS  
**Primary audience:** Household cooks

## Product Overview

Recipe Card Scanner is a native iOS app that transforms printed, handwritten, or photographed recipes into clean, editable, and interactive digital recipes.

Users can scan physical recipe cards or import images from Photos. The app extracts the recipe’s title, ingredients, quantities, serving size, instructions, cooking times, and embedded timers. Users can adjust the serving size, receive intelligently converted quantities, view estimated nutrition, and follow recipes through a guided cooking mode with multiple timers.

The app also helps users decide what to cook. Users can search and filter their recipe collection by duration, course, ingredients, meat, dairy, dietary preferences, and allergens. They can photograph ingredients in their fridge or pantry and discover which saved recipes they are ready—or nearly ready—to make.

No account is required. Recipes are stored locally with optional private iCloud synchronization.

### Product principles

- Make digitizing recipes faster than typing them manually.
- Preserve the history and personality of original recipe cards.
- Never silently trust uncertain AI-generated information.
- Keep calculations reliable and explainable.
- Make the app easy to use with one hand while cooking.
- Keep household recipe data private.
- Do not require an account for core functionality.

### Assumptions

- The MVP will be English-only.
- The first release will be designed primarily for iPhone.
- Users will review extracted recipes before finalizing them.
- GPT will assist with recipe extraction, ingredient recognition, categorization, and nutrition estimates.
- Serving-size calculations and timer countdowns will use deterministic application logic rather than GPT.
- Fridge-photo search will initially search only the user’s saved recipe collection.
- Nutrition and allergen information will be clearly labeled as estimated.
- Fridge photos will identify visible ingredients but will not reliably determine exact quantities, freshness, or expiration.

## Problem Statement

Many households have valuable recipes stored on handwritten cards, printed pages, screenshots, and photographs. These recipes can be difficult to organize, search, resize, or follow while cooking.

Traditional scanning applications preserve an image but do not transform it into a useful cooking experience. Manually retyping recipes is time-consuming, and physical cards do not support serving adjustments, search, nutrition estimates, timers, or ingredient-based discovery.

At the same time, users often have food at home but struggle to decide what they can make with it. They need a fast way to compare available ingredients with trusted recipes they already own.

The product should turn physical recipes into a structured household recipe library and make that library genuinely useful during planning and cooking.

## Goals & Success Metrics

### Goals

- Convert printed and handwritten recipe cards into structured recipes.
- Preserve original recipe images alongside the digital version.
- Make recognition errors easy to find and correct.
- Automatically resize ingredient quantities based on serving count.
- Present scaled quantities in familiar kitchen measurements.
- Generate estimated nutrition facts from recognized ingredients.
- Detect likely dietary properties and allergens.
- Provide step-by-step cooking instructions.
- Detect timers within instructions and support multiple active timers.
- Make recipes searchable by title, ingredient, source, duration, course, and dietary properties.
- Recognize ingredients from fridge or pantry photos.
- Recommend saved recipes based on the ingredients a user has.
- Store recipes locally with optional iCloud synchronization.

### Initial success metrics

- At least 80% of scanned recipes are saved after review.
- At least 85% of printed recipe fields require no manual correction.
- At least 70% of supported handwritten recipes produce a usable draft.
- A typical recipe can be scanned, reviewed, and saved in under two minutes.
- Serving-size calculations produce valid quantities in at least 99% of supported cases.
- Users can find a recipe using search and filters in under 15 seconds.
- At least 70% of users accept a fridge-scan ingredient list after no more than two corrections.
- At least 40% of completed fridge scans result in a recipe being opened.
- At least 30% of saved recipes are reopened within 30 days.
- Fewer than 2% of cooking sessions encounter a timer-related failure.
- A majority of beta users find the cooking view easier to use than the original card.

## Target Users

### Primary users

Home cooks with collections of family recipe cards, printed recipes, screenshots, or recipe photos who want to preserve and actively cook from them.

### Secondary users

- Families preserving handwritten recipes from parents or grandparents.
- Home cooks who frequently resize recipes.
- People who want to use ingredients already available at home.
- Users who want a searchable replacement for a physical recipe box.
- Household members accessing a shared recipe collection through Apple devices.

## User Stories

### Scanning and organization

- As a user, I want to photograph a recipe card so I do not have to type it.
- As a user, I want to import recipe images from Photos.
- As a user, I want the app to understand printed and handwritten text.
- As a user, I want to scan both sides or multiple pages of a recipe.
- As a user, I want to compare extracted information with the original image.
- As a user, I want to correct uncertain or incorrect fields before saving.
- As a user, I want to preserve the original card image with the recipe.
- As a user, I want to create or edit a recipe manually.
- As a user, I want to organize recipes into favorites and collections.

### Recipe search and discovery

- As a user, I want to search by recipe title or ingredient.
- As a user, I want to filter recipes by active or total time.
- As a user, I want to browse appetizers, main dishes, side dishes, desserts, and other courses.
- As a user, I want to find recipes that contain or exclude dairy.
- As a user, I want to find recipes that contain meat, are meatless, or contain a particular type of meat.
- As a user, I want to combine filters, such as meatless main dishes under 30 minutes.
- As a user, I want to see when a recipe’s category or dietary information is uncertain.

### Fridge-photo search

- As a user, I want to photograph ingredients in my fridge or pantry.
- As a user, I want to review and correct the ingredients recognized from my photos.
- As a user, I want to see recipes I can make using the ingredients I have.
- As a user, I want to know which ingredients are missing from a recipe.
- As a user, I want recipes ranked by how closely they match my available ingredients.
- As a user, I want common household staples considered during matching.

### Preparation and cooking

- As a user, I want to increase or decrease the serving size.
- As a user, I want awkward measurements converted into familiar units.
- As a user, I want to check off ingredients as I prepare them.
- As a user, I want step-by-step instructions that are easy to read while cooking.
- As a user, I want timers detected from recipe instructions.
- As a user, I want to run several labeled timers simultaneously.
- As a user, I want estimated nutrition facts per serving.
- As a user, I want likely allergens and dietary attributes clearly identified.

### Storage

- As a user, I want my recipes available without creating an account.
- As a user, I want my recipes available offline.
- As a user, I want the option to synchronize recipes between my Apple devices using iCloud.

## Features & Requirements

### 1. Recipe Capture

Users can:

- Scan recipes using the iPhone camera.
- Import images from Photos.
- Capture both sides of a recipe card.
- Capture recipes spread across multiple cards or pages.
- Crop, rotate, reorder, retake, or remove images.
- Preserve original images after extraction.

The capture experience should detect and warn about:

- Blurry images
- Glare
- Shadows
- Low contrast
- Cut-off content
- Poor framing

The app should save captured images locally before beginning cloud processing whenever practical.

### 2. Text Recognition and Recipe Extraction

The app should extract, when available:

- Recipe title
- Description
- Author or source
- Original serving size or yield
- Ingredient sections
- Ingredient names
- Ingredient quantities and ranges
- Measurement units
- Preparation qualifiers, such as “divided” or “finely chopped”
- Ordered instructions
- Instruction sections
- Preparation time
- Active time
- Cooking time
- Resting or chilling time
- Total time
- Cooking temperatures
- Timers mentioned in instructions
- Notes
- Course
- Categories and tags

The app should use text recognition and GPT-assisted interpretation to transform content into a defined recipe schema.

Requirements:

- Preserve the original recognized text.
- Identify fields with low confidence.
- Leave missing information empty unless it is explicitly marked as inferred.
- Never present invented information as though it appeared on the original card.
- Allow extraction to be retried without overwriting user corrections.
- Preserve the original images even if extraction fails.

### 3. Review and Correction

Before finalizing a recipe, users should receive a review screen containing:

- The original image and structured recipe.
- Highlighting for uncertain or unreadable fields.
- Direct editing of every extracted field.
- Controls to add, remove, split, merge, or reorder ingredients and steps.
- A way to mark text as intentionally omitted.
- A comparison between original and interpreted quantities.
- Confirmation before replacing an existing recipe.

Users can save an incomplete recipe as a draft.

### 4. Recipe Library

The recipe library should include:

- Recipe cards with title, image, course, and cooking time.
- Favorites.
- User-created collections.
- Recently added recipes.
- Recently viewed recipes.
- Recently cooked recipes.
- Draft recipes.
- Duplicate detection based on title, source image, and ingredient similarity.

The library should remain functional offline for saved content.

### 5. Search and Filters

Users can search by:

- Recipe title
- Ingredient
- Source
- Collection
- Category
- Tag
- Free-text query

Users can filter by:

- Active preparation time
- Total recipe time
- Course
- Contains dairy
- Dairy-free
- Contains meat
- Meatless
- Meat type
- Dietary tags
- Likely allergens
- Included ingredients
- Excluded ingredients
- Favorites
- Recently cooked

Initial course categories include:

- Breakfast
- Appetizer
- Main dish
- Side dish
- Soup
- Salad
- Snack
- Dessert
- Drink
- Sauce or condiment
- Bread or baked good
- Other

Requirements:

- Multiple filters can be combined.
- Active time and total time must be clearly distinguished.
- Time shortcuts should include under 15, 30, 45, and 60 minutes.
- Users can enter a custom maximum duration.
- Results update as filters change.
- Applied filters appear as removable controls.
- Users can clear one filter or all filters.
- Recipes with missing metadata should be labeled rather than silently excluded.
- AI-generated categories and dietary properties remain editable.
- Conventional keyword search and filters use the local structured index and work offline.

#### AI conversational discovery

The Discover tab accepts natural requests such as “I’m in the mood for fish, I have lemon and potatoes, and it should take under 30 minutes.”

Requirements:

- Every saved recipe is converted into a semantic search document containing its title, summary, course, duration, ingredients, tags, dietary attributes, allergens, and notes.
- The app generates an embedding when conversational search first needs a recipe and stores the resulting vector locally with that recipe.
- A recipe is re-embedded when its search document or configured embedding model changes.
- Query embeddings are compared with saved recipe vectors locally using cosine similarity; a personal library does not require a separate vector-database dependency.
- The semantic shortlist is sent to the configured reasoning model to interpret time, mood, ingredient, dietary, allergen, and kosher constraints and return an explained ranking.
- Hard safety and dietary constraints must never be silently relaxed. Any compromise appears as a visible caveat.
- The same natural-language request may search public recipe pages on kosher.com for additional attributed results. Tablekeep does not copy or vectorize the entire kosher.com catalog.
- The interface shows when it is indexing, retrieving, and comparing results rather than presenting an indefinite spinner.
- Recipe text is sent to the configured embeddings endpoint when an embedding is created; stored vectors remain in the user's local SwiftData store unless iCloud sync is enabled.

### 6. Fridge and Pantry Photo Search

Users can take or import one or more photos of:

- A refrigerator
- A freezer
- A pantry
- A countertop
- A group of individual ingredients

The app analyzes the photos and produces a proposed list of visible ingredients.

Before searching, users can:

- Confirm recognized ingredients.
- Remove incorrect ingredients.
- Add missed ingredients manually.
- Rename an ingredient.
- Add an optional quantity.
- Mark staple ingredients they normally keep at home.

After confirmation, the app compares available ingredients with saved recipes.

Each result should display:

- Available required ingredients
- Missing required ingredients
- Optional missing ingredients
- Ingredient match percentage
- Active and total time
- Course
- Dietary and allergen indicators
- Possible substitutions when appropriate

Users can view results in three groups:

- **Ready to Make:** All required ingredients appear to be available.
- **Almost There:** One or two required ingredients are missing.
- **All Matches:** Recipes ranked by ingredient coverage.

Ranking should prioritize:

1. Recipes for which all required ingredients are available.
2. Recipes missing only optional ingredients or confirmed household staples.
3. Recipes missing the fewest required ingredients.
4. Recipes matching selected time, course, and dietary filters.
5. Favorites and recently cooked recipes when other factors are equal.

Requirements:

- Users must confirm recognized ingredients before recipe matching.
- Multiple photos can contribute to one search session.
- Packaged products should be recognized from visible labels when possible.
- The system should not assume that a container is full or usable.
- A fridge scan is temporary by default.
- Users can optionally save a confirmed ingredient list.
- The app should not claim reliable freshness, expiration, or quantity detection.
- The feature should explain why each recipe was recommended.

### 7. Ingredient Matching

Recipe matching should use normalized ingredient identities instead of exact wording.

Examples:

- “Scallions” can match “green onions.”
- “Bell pepper” can match “red pepper” as a partial match.
- “Chicken breast” can match a recipe requiring chicken.
- “Milk” should not automatically match “coconut milk.”
- A possible substitute should not be treated as an exact match.

The system should distinguish:

- Exact matches
- Broad or partial matches
- Possible substitutions
- Required missing ingredients
- Optional missing ingredients
- Household staples

GPT may assist with ingredient normalization and substitution suggestions. Final recipe scoring should use explainable application logic.

### 8. Serving-Size Adjustment

Users can select common multipliers or enter a target serving count.

Requirements:

- Ingredient quantities update immediately.
- The original serving count and quantities remain recoverable.
- Scaling uses deterministic calculations.
- Ranges such as “2–3 tablespoons” scale correctly.
- Mixed numbers and fractions display naturally.
- Count-based ingredients are handled sensibly.
- Non-scalable phrases such as “salt to taste” remain unchanged.
- Quantities inside instructions update only when they can be confidently linked to an ingredient.
- Users receive a warning when scaling may affect cooking time, temperature, vessel size, or batch count.
- Nutrition values recalculate per serving.

If the original serving count is missing, the user should be prompted to enter one before scaling.

### 9. Intelligent Unit Conversion

The app should convert awkward calculated quantities into kitchen-friendly measurements.

Examples:

- `0.67 tablespoon` becomes `2 teaspoons`.
- `0.5 cup` displays as `½ cup`.
- `1.5 tablespoons` may display as `1 tablespoon + 1½ teaspoons`.

Requirements:

- Prefer common fractions over long decimals.
- Support US customary and metric units.
- Allow users to choose a preferred measurement system.
- Avoid weight-to-volume conversion without reliable density information.
- Do not imply that weight and volume are interchangeable.
- Allow users to reveal the exact calculated quantity.
- Preserve the original measurement for reference.

### 10. Ingredient Checklist

Users can:

- Check off ingredients while preparing a recipe.
- Reset the checklist.
- View ingredients grouped by recipe section.
- Copy or share an ingredient list.
- See scaled quantities in the checklist.

Checklist state should be temporary to the cooking session unless the user chooses to preserve it.

### 11. Guided Cooking Mode

Cooking mode presents one step at a time with:

- Large, readable text.
- Previous and next controls.
- Overall recipe progress.
- Relevant ingredients and quantities for each step.
- Completed-step tracking.
- Quick access to the full ingredient list.
- Active timers visible throughout the session.
- Screen-awake behavior during active cooking.
- Support for Dynamic Type, VoiceOver, increased contrast, and reduced motion.

AI may suggest how instructions should be divided into steps, but users can edit the step structure.

### 12. Timers and Cooking Tasks

The app should detect durations in instructions, such as “bake for 25 minutes,” and convert them into tappable timer suggestions.

Requirements:

- Multiple timers can run simultaneously.
- Every timer has a descriptive label.
- Suggested durations can be edited before starting.
- Users can create timers manually.
- Users can pause, resume, rename, or cancel timers.
- Timers continue while the app is backgrounded.
- Local notifications fire when timers finish.
- Completing a step does not automatically cancel its timer.
- Timer state survives accidental app closure or device restart when possible.
- Notification permission problems are communicated clearly.

### 13. Nutrition Estimates

GPT and an appropriate supporting nutrition source should identify ingredients and estimate the following per serving:

- Calories
- Total fat
- Saturated fat
- Carbohydrates
- Fiber
- Sugars
- Protein
- Sodium

Requirements:

- Nutrition values recalculate when serving size changes.
- Results are labeled as estimates.
- Users can inspect which ingredient interpretations produced the estimate.
- Unrecognized ingredients and missing quantities reduce the displayed confidence.
- Users can correct ingredient matches and quantities.
- The app should decline to provide an estimate when information is too incomplete.
- The app must not make medical claims.
- Nutrition estimates must include an appropriate disclaimer.

### 14. Dietary and Allergen Information

The app may identify likely:

- Vegetarian status
- Vegan status
- Dairy
- Gluten
- Eggs
- Peanuts
- Tree nuts
- Soy
- Fish
- Shellfish
- Sesame
- Meat type

Requirements:

- Users can correct dietary and allergen classifications.
- Filters can include or exclude relevant categories.
- Allergen detection is presented as an aid, not a guarantee.
- The app warns that ingredient brands, substitutions, preparation methods, and cross-contamination cannot be verified.
- The app must avoid describing a recipe as safe for an allergy based solely on AI analysis.

### 15. Manual Recipe Creation and Editing

Users can create a recipe without scanning and edit:

- Title
- Images
- Source
- Serving count
- Ingredient sections
- Ingredients and quantities
- Instruction sections
- Instructions
- Times and temperatures
- Timer suggestions
- Course and tags
- Notes
- Dietary and allergen attributes
- Nutrition overrides

All user-entered corrections take priority over later AI processing.

### 16. Local Storage and iCloud Synchronization

- No product-specific account is required.
- Recipes are stored locally.
- Core saved recipes remain available offline.
- Users can optionally enable private iCloud synchronization.
- Recipe data, images, favorites, collections, and edits synchronize between supported Apple devices.
- The app communicates synchronization status and errors.
- Conflicting edits should not silently overwrite user data.
- Cloud-dependent AI features clearly communicate when internet access is required.
- Users can delete local and iCloud-synchronized recipe data.

### 17. Live Recipe Cooking Assistant

Every saved recipe includes an AI cooking assistant that can answer contextual questions while the user reviews or cooks the recipe.

Users can ask questions such as:

- What can replace an ingredient I do not have?
- What does a measurement mean in tablespoons, teaspoons, grams, or ounces?
- What did the AI infer from an unclear part of the original card?
- What should I watch for during the current cooking step?
- What can be prepared ahead of time?

Requirements:

- Answers stream into the interface as they are generated.
- The assistant receives the saved ingredients, directions, serving size, uncertain extraction notes, nutrition estimate, and substitutions as recipe context.
- Conversation history is saved locally with the recipe and can be cleared without changing the recipe.
- The assistant never silently changes ingredients, directions, nutrition, or extraction results.
- Clarifications and corrections are presented as proposed changes until explicitly accepted by the user.
- Substitution answers include quantities, method changes, expected taste or texture changes, allergen implications, and kosher meat, dairy, or pareve implications.
- Exact unit equivalences are distinguished from ingredient-dependent estimates.
- AI Markdown is rendered as headings, emphasis, and lists rather than exposing raw formatting markers.
- Users can start a continuous GPT Live conversation that streams microphone audio to OpenAI Realtime and plays the model's spoken response.
- GPT Live Transcribe provides live captions, and completed user and assistant turns are saved with the recipe conversation.
- Voice activity detection supports natural turn-taking and lets the cook interrupt a response by speaking.
- The live experience uses a dedicated immersive screen with visible connecting, listening, speaking, muted, and failed states; microphone and output activity animate the central voice object.
- The assistant speaks a brief greeting after the Realtime session is accepted so successful audio output is immediately apparent.
- The assistant remains accessible from both recipe detail and guided cooking mode.
- The interface reminds users to verify allergens, kosher certification, safe temperatures, and doneness.

## Non-Goals

The MVP will not include:

- Public user accounts or profiles.
- A public recipe marketplace.
- A social feed.
- Restaurant or commercial-kitchen workflows.
- Medical-grade nutrition information.
- Guaranteed allergen detection.
- Reliable food freshness or expiration detection from images.
- Reliable quantity estimation from fridge photos.
- Automatic grocery ordering.
- Meal-planning calendars.
- Persistent automatic pantry inventory.
- Receipt scanning.
- Website recipe importing.
- Searching the wider internet for recipes beyond the explicitly supported kosher.com source.
- AI generation of entirely new recipes from fridge contents.
- Android or web applications.
- Real-time collaborative editing.
- Fully offline handwritten-recipe extraction.

## UX / Design Notes

### Primary scan flow

1. Open the app.
2. Tap **Scan Recipe**.
3. Photograph a card or select images.
4. Review and adjust captured images.
5. Wait for extraction.
6. Compare the structured recipe with the original.
7. Correct uncertain fields.
8. Save the recipe.
9. Open it in standard or cooking view.

### Fridge-search flow

1. Tap **Scan My Fridge**.
2. Photograph the fridge, freezer, pantry, or selected ingredients.
3. Review the detected ingredient list.
4. Correct, add, or remove ingredients.
5. Optionally select time, course, or dietary filters.
6. View **Ready to Make**, **Almost There**, and other matches.
7. Open a recipe and begin cooking.

### Navigation

Recommended primary destinations:

- Recipes
- Collections
- Cooking
- Settings

Prominent actions should be available for:

- Scanning a recipe
- Scanning the fridge
- Searching and filtering
- Resuming an active cooking session

### Visual direction

- Warm, calm, and household-oriented.
- Original cards remain visually connected to the digital recipe.
- High contrast and generous type sizes.
- One-handed controls where practical.
- Large touch targets suitable for kitchen use.
- Minimal need for precise gestures.
- Clear differentiation between confirmed and AI-inferred information.

### Important interface states

Designs must account for:

- Blurry or unreadable scans
- Partially recognized recipes
- Missing serving counts
- Uncertain ingredients
- Uncertain course or dietary classifications
- Failed or unavailable cloud processing
- Nutrition unavailable
- No fridge-photo matches
- Incorrect fridge ingredient recognition
- iCloud synchronization conflicts
- Multiple active timers
- Notification permission denied
- Offline use

No Figma design has been provided. The initial visual direction is therefore a working assumption.

## Technical Considerations

### Suggested iOS architecture

- Swift and SwiftUI for the native interface.
- Apple Vision or VisionKit for capture and initial text recognition.
- SwiftData or Core Data for local persistence.
- CloudKit for optional iCloud synchronization.
- UserNotifications for timer completion alerts.
- End-timestamp-based timer persistence.
- A local search index for offline recipe filtering.

### Recipe-extraction pipeline

1. Capture and enhance the recipe image.
2. Perform initial text recognition.
3. Send recognized text—and an image when needed—to a secured GPT integration.
4. Request a structured response matching a strict recipe schema.
5. Validate units, quantities, and required fields.
6. Assign confidence indicators.
7. Present the result for user review.
8. Save the confirmed structured recipe and original images.

### Fridge-recognition pipeline

1. Capture one or more images.
2. Detect visible ingredients and readable package labels.
3. Normalize detected items into ingredient records.
4. Assign confidence levels.
5. Present the detected list for confirmation.
6. Compare confirmed ingredients with normalized recipe ingredients.
7. Rank recipes using deterministic, explainable rules.

### AI security

The GPT API key must not be embedded in the iOS application.

Requests should pass through a controlled backend that:

- Protects credentials.
- Authenticates legitimate app requests.
- Validates inputs and structured outputs.
- Applies rate and usage limits.
- Supports model changes.
- Limits unnecessary retention.
- Filters unsupported or malformed responses.

GPT should assist with interpretation, classification, ingredient recognition, nutrition analysis, and conversational search ranking. Deterministic application logic still controls serving calculations, timers, explicit filters, vector similarity, and safety exclusions.

### Core data entities

- Recipe
- Source image
- Ingredient section
- Ingredient
- Instruction section
- Instruction step
- Timer suggestion
- Nutrition estimate
- Dietary or allergen attribute
- Collection
- Cooking session
- Fridge scan
- Detected ingredient
- Ingredient match
- Search filter

Each parsed ingredient should retain:

- Original text
- Canonical name
- Quantity
- Unit
- Preparation notes
- Ingredient family
- Optional or required status
- Recognition confidence
- User-confirmation status
- Possible aliases

### Privacy

- Clearly disclose when images or text are sent for cloud processing.
- Request explicit permission before processing fridge photos remotely.
- Collect only the information required to process recipes.
- Define server-side retention and deletion behavior.
- Allow deletion of local and iCloud-synchronized data.
- Do not use personal recipes or household photos for model training without separate, explicit consent.
- Treat handwritten cards and fridge photos as potentially sensitive household information.
- Remove unnecessary image metadata before upload where practical.

### Reliability

- Preserve original scans when extraction fails.
- Save drafts locally before cloud processing where possible.
- Never overwrite user corrections during reprocessing.
- Keep timers independent of network availability.
- Maintain offline access to saved recipes.
- Clearly label incomplete or uncertain data.
- Version the structured recipe schema for future migrations.
- Use recoverable conflict handling for iCloud synchronization.

## Risks & Open Questions

### Key risks

- Cursive, faded, stained, or damaged cards may be difficult to recognize.
- AI extraction may omit, alter, or invent recipe information.
- Fridge photos may contain overlapping, hidden, or ambiguous ingredients.
- Packaging may be recognizable even when it is empty or expired.
- Exact ingredient quantities will often be unavailable from photos.
- Nutrition estimates may be inaccurate when quantities or ingredient varieties are unclear.
- Incorrect dietary or allergen classifications could create safety concerns.
- Serving adjustments may require changes to equipment, temperature, or cooking time.
- Fridge-photo recognition and recipe analysis may create significant ongoing AI costs.
- Recipe images may consume substantial local and iCloud storage.
- iCloud conflict resolution may become complex across multiple devices.
- Users may over-trust AI-generated nutrition, allergen, or ingredient information.

### Open questions

- Should iCloud synchronization be opt-in or enabled by default?
- How should recipes be shared when household members use different Apple IDs?
- Which nutrition database should complement GPT ingredient recognition?
- How should recipes without an original serving count be handled beyond requesting user input?
- Which ingredients should count as default household staples?
- Should saved fridge ingredient lists expire automatically?
- Should original handwriting influence the app’s visual presentation?
- Does the MVP require recipe export, printing, or PDF creation?
- Should AI usage be supported through a subscription, scan limits, credits, or a one-time purchase?
- What minimum iOS version should be supported?

## Release Plan

### MVP

- Camera scanning and photo import
- Printed and handwritten recipe extraction
- Multi-card and multi-page recipes
- Original image preservation
- Extraction review and correction
- Manual recipe creation and editing
- Recipe library
- Search by title, ingredient, and source
- Filters for time, course, meat, dairy, dietary attributes, and allergens
- Serving-size adjustment
- Intelligent quantity and unit formatting
- Ingredient checklist
- Step-by-step cooking mode
- Multiple timers and notifications
- Estimated nutrition
- Dietary and allergen indicators
- Fridge and pantry photo scanning
- Ingredient confirmation
- Ready-to-make and almost-there recommendations
- Missing-ingredient explanations
- Local storage
- Optional iCloud synchronization

### V1

- Improved collections and tagging
- Shared family recipe workflows
- Saved fridge and pantry ingredient lists
- Custom household staples
- Shopping lists generated from missing ingredients
- Improved substitution recommendations
- Barcode scanning for packaged ingredients
- Recipe export and printing
- iPad-optimized layout
- Siri and App Intents support

### V2

- Persistent household inventory
- Expiration reminders
- Receipt scanning
- Automatic inventory updates
- Meal planning
- Recommendations based on ingredients nearing expiration
- Recipe discovery beyond the saved library
- AI-generated recipe suggestions
- Hands-free cooking controls
- Additional languages
- On-device AI processing where technically practical

## Next Steps

- Validate the concept with 5–10 households that own physical recipe collections.
- Collect a test set containing printed cards, cursive handwriting, stains, corrections, and multi-card recipes.
- Collect representative fridge and pantry photos for recognition testing.
- Prototype the scan, review, search, fridge-match, and cooking flows.
- Define the structured recipe and normalized ingredient schemas.
- Define measurement-conversion and recipe-ranking rules.
- Evaluate text recognition and GPT extraction accuracy.
- Evaluate fridge ingredient recognition accuracy.
- Select a reliable nutrition data source.
- Establish privacy, retention, and AI-processing policies.
- Determine pricing based on expected AI-processing and image-storage costs.

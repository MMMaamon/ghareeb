# Display languages

The Arabic product copy is the source key. The eight JSON catalogues in
`assets/l10n` use the same keys. Translate only app-owned copy. Use
`context.tr('…')` in widget builds to subscribe to Material's resolved locale.
For interpolated copy use numbered placeholders and a list of values.
For example, `context.tr('إخفاء {0}', [label])` substitutes once even if
the label contains a placeholder. Keep server codes, original strings,
pseudonym identifiers and routing keys stable. Never use free text as a catalogue key. The immutable, per-isolate catalogue serves derived labels
without a widget context. Recompute labels on access, not when saving.

## Detection and privacy

On the hosted HTTPS site the client requests `/api/display-language` on
the same origin at startup. The Worker in `edge/index.js` uses the edge's
country metadata via `request.cf.country` or the forwarded `CF-IPCountry`
header when a dispatch proxy omits the original metadata. It does not read an IP address, persist a country, call
a third party, or ask for device location. It returns a supported two-letter
code or HTTP 204 with no content. Some multilingual countries use weighted
browser preferences to break ties. The source of the country estimate
depends on the host. Proxies and VPNs can affect it.

A timeout of 1.3 seconds, no mapping or an unavailable endpoint defers to
the first supported device language, then Arabic. File copies, loopback
HTTP and native builds use the device directly. The short pre-launch
loading message follows browser preferences. The main interface uses
the selection in the installation store, if present. Guest sessions use
an isolated in-memory store. Selecting Automatic clears that preference.

## Maintenance

Keep the enum, regional choices and translations in sync. Chinese uses
simplified characters and Korean uses ko-KR. The bundled Noto subsets
cover the product copy, common simplified Han and modern Hangul. Rare
characters in contributions may require a platform fallback. Validate new
glyphs and have regional readers review copy before a production launch.
The optional API 3 text migration comes after the fortnight migration and
keeps the current content checks. It does not add multilingual abuse
dictionaries. The demo and local tests need no external account.

Run from the Flutter project directory.

```sh
flutter analyze
flutter test test/language_test.dart test/translated_data_test.dart test/language_ui_test.dart
python3 -B -m unittest discover -s tool -p 'test_*.py'
node --test tool/edge_language_test.cjs tool/test_startup.cjs
```

For a server-backed deployment stage build/web into dist/client and copy
edge/index.js into dist/server/index.js. Bind static files as ASSETS.
A static-only host can serve the client, with device fallback.

To reproduce the gallery run the following after installing Flutter. The
captures use simulated screen sizes and fictional members.

```sh
flutter test --dart-define=GHAREEB_UI_REVIEW=true test/ui_review_test.dart test/online_feed_test.dart test/language_ui_test.dart test/translation_ui_test.dart test/discussion_translation_test.dart test/translation_flow_test.dart test/reading_translation_flow_test.dart
python3 -B tool/language_review.py build/ui-review Ghareeb-UI-Review.html
```

After building the two HTML files, `node tool/language_smoke.cjs Ghareeb.html Ghareeb-Guest.html`
runs offline browser checks with Playwright and a Chromium executable.

## Translating individual messages

The read-only translation sheet uses a target independent of the interface
locale. Feed it the untouched author text. Only pass an original catalog key
for a known fictional example. Set `private: true` for conversation, café and
scenario content. The dedicated guest session always forces local processing.

The engine checks the demo catalog and bundled full-phrase index first, then
tries device translation. A chosen source overrides language hints. On web,
the adapter uses the browser's Translator API when available. LanguageDetector
is optional and only used when installed. Creating a translator can require
a language pack download. Native builds currently use the fallback adapter.
The engine owns one operation. Replacing the input, changing the pair or
closing the sheet disposes the operation and discards any late results.

The optional online translator described below also covers public discussion
reading and the standalone editor. Both request one-time permission for
each text. They never reuse automatic or manual feed permissions.

Keep one unique row per concept in `assets/translation/phrases.json`, with
a non-empty value for each language. Every sentence of a message must match in the same source language. Run
`flutter test test/translation_*_test.dart test/compose_translation_test.dart test/discussion_translation_test.dart`
and `node tool/translation_smoke.cjs Ghareeb.html Ghareeb-Guest.html`.
The offline browser checks include a simulated device adapter and cannot
assess the quality of a real translation model.

### Reading and drafting

`community/discussion_translation.dart` resolves the current item, author and
visible replies using `communityProvider`. It orders replies chronologically.
Switching items disposes the previous sheet body and pending request. Only
the chosen target language carries over. The reader closes if the source or
session disappears. It never updates the thread's read position.

`translateDraft` is local-only. A second explicit action returns the text to
the composer. The composer validates the active session, original text, quote
and length again. Undo is scoped to this editor and expires on a new edit.
Applying a result does not submit a post or save a draft.

The local matcher checks a whole expression in `phrases.json`, then closed
sentence patterns in `patterns.dart`. Longer messages can join these through
`sentences.dart`. Mentions, emoji at sentence edges and line breaks remain
in place. The entire message goes through the device adapter if any part
fails, language hints conflict or the local matcher reaches its limits.
The local patterns are a finite vocabulary, not an open-ended language model.

To extend a pattern include one column per supported language. A # marks the
slot and ~ separates accepted aliases. The first form is used for output.
Review grammatical cases, punctuation and the full nine-language round-trip
tests when adding a new form.

### Loading after an upgrade

The web client carries both plain and versioned asset trees. Keep the plain
tree complete. The Worker maps numbered asset URLs to the matching plain file
so an earlier loader can still request fonts, icons, translations and the
asset manifest after an upgrade. Only GET and HEAD are mapped. HTML and
program entry points use no-store. Run the edge tests after staging.

### Conversation translation and phrase selection

Use `TranslationReaderButton` for private transcripts. Its items callback
must watch the active session and return only authorized messages, in
reading order, with unique stable ids. Resolve message bodies from the
current repository on every change. Return an empty list on revocation.
The sheet keeps the chosen target until dismissal and never offers to send
private content to a translation service. Only example messages can have
a catalogue key. User input is never interpreted as a key.

Connect `LocalDraftButton` to the current controller and its draft update
callback. Pass the same character limit used by the message validator.
Keep the access check inside the originating provider scope. Applying a
translation only edits the draft. An edit, send, controller replacement or
session change must invalidate undo. For an empty field the picker returns
a source phrase and both languages for preview before insertion.

Each row in `assets/translation/phrases.json` must have one string for each
language and one category from `PhraseCategory`. Categories survive reordering.
The picker searches both languages and indexes only the bundled catalogue.
Run the following checks when changing access rules or the phrase catalogue.

```sh
flutter test test/phrase_picker_test.dart test/cafe_translation_test.dart test/chat_translation_test.dart test/translation_flow_test.dart test/translation_ui_test.dart
```

### Reading language

The interface locale and the optional reading language have independent
controls. Automatic reading starts off. A tap on Show translation replaces
only the current body. The language control expands a list within that
card. The discussion reader remains available as a separate action.
Only the explicit feed action or reading preferences change the global
target. The local member stores one language code
under the installation prefix and member ID. A temporary guest uses memory.
Local account erasure includes the reading key.

ReadingBody renders a translation at the point of display. Pass the entry
and a builder for the content, keeping author and navigation labels
outside. The second builder argument removes preview limits after an
explicit translation so both versions are readable without leaving the
card. Compact references remain short. The manual result stays in the
mounted widget only. Changing the entry, reader, repository, display locale
or reading preference resets it. Editing the text or cancelling discards
pending results, even if the device completes later. The search index and raw entry remain in their original language.
Only known fictional examples use the app catalogue. For other posts the
auto-disposed Riverpod family uses a visible entry ID and a target language,
shares work between surfaces, and cancels work on access or source changes.
Installed browser models are optional. Automatic requests cannot initiate
model downloads. An explicit per-session switch allows the feed to try the
online service if device translation fails. Failures leave the source readable. Private chat and draft translation
remain manual.

Run the reading tests and the standalone browser check after a release build.

```sh
flutter test test/inline_translation_test.dart test/reading_language_test.dart test/reading_state_test.dart test/reading_translation_flow_test.dart test/translation_engine_test.dart
TEST_JOIN=1 TEST_INLINE_REPLY=1 node tool/smoke.cjs Ghareeb.html
```

To simulate an installed model and a model that would require a download,
set `TEST_READY_PACKS=1` as well. The offline fixture checks translator
creation, inputs, disposal and the original board before and after reading.

### Optional online translation

The hosted HTTPS build offers online translation under the original entry
if the catalogue, phrase book and local engine could not translate it.
The source can be corrected in the card. Ambiguous text needs a source
selection. The language hint is local and may be wrong. Do not use it for
identity, moderation or access decisions.

The manual and automatic grants live in onlineConsentProvider. Neither
grant survives member or repository replacement or a page reload. A tap
grant covers manual requests only. A separate switch in reading settings
covers eligible entries loaded with a reading preference, including list
previews. Both default to off. Drafts, chat, café, guest sessions and local
copies stay on device. Changing content invalidates outstanding results.

The hosted Flutter build sends each segment directly to MyMemory's
documented GET endpoint after consent. No public proxy or key is used.
The browser omits credentials and the referrer, rejects redirects and
disables caching for these requests. The provider receives the IP address,
language pair and text in the query, and may retain them. Do not translate
sensitive information. The app does not log requests or responses.
Review the provider's retention terms and quotas before scaling up.

Only the nine supported codes are used. The request handles up to 1,200
code points. Each query uses one paragraph fragment of at most 500 UTF-8
bytes. They run sequentially with a 15-second timeout per call. Duplicate
lines are reused only within the same invocation. A failed fragment cancels
the remaining work without displaying partial output or a provider message.

- https://mymemory.translated.net/doc/spec.php
- https://mymemory.translated.net/doc/usagelimits.php
- https://mymemory.translated.net/terms-and-conditions

Run `flutter test test/online*_test.dart`. Those tests use an injected
transport. Verify the public endpoint separately with a fictional example.
The direct online path is available only over HTTPS. Local HTTP previews,
the standalone bundles and guest sessions keep device-only behavior.

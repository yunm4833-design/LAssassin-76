## LAssassin-76 0.6.0

- Updated the macOS Audio Unit editor integration to JUCE 8.0.13. The AU declares its sandbox compatibility, and the AU and VST3 use distinct macOS bundle identifiers. The existing AU component codes and VST3 plug-in ID are retained for saved sessions.
- Added **SETUP → UI SCALE** with - and + buttons, from 60% to 150%. The setting is saved per instance in the DAW project. New and older Mac sessions without a saved scale open at 75%, and Windows starts at 100%.
- Added a macOS release check that instantiates the installed AU, opens its Cocoa editor inside a native host window, requests a second view while the first still exists, and tests reopening after closure.

For Logic Pro, replace the complete LAssassin-76.component bundle, restart Logic, and rescan LAssassin-76 in Plug-in Manager. The Mac Universal packages are ad-hoc signed test builds for macOS 11 and later.

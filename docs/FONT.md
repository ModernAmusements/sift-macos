# Neo Grotesque

Sift uses **Neo Grotesque-P5M5** for all app type. ModernAmusement (Shady Nathan Tawfik) supplied the typeface; it is not covered by the application's MIT license. It is reused from the explicitly named iPhone template at the owner's direction.

File: `Sift/Resources/Fonts/SiftNeo-P5M5.ttf`. `Typo.registerFont()` registers it with CoreText at launch and `ATSApplicationFontsPath` supports bundle lookup. There is one face; hierarchy comes from size, color and tracking. The PostScript name is `SiftNeo-P5M5`.

When replacing it, update `Sift/Design/Theme.swift`, regenerate with `xcodegen generate`, and verify every screen at scaled text sizes.

# Design brief: Unspliced app icon and About art

Give this brief to a designer or an image or design model as it stands. The deliverables at the end are the exact files the app loads, so the artwork can be dropped in without code changes.

## The product

Unspliced is an iOS podcast player that finds the ads stitched into podcast episodes and skips them, so the show plays as one clean, continuous piece of audio. It runs on iPhone, iPad and CarPlay. Its personality is calm, precise, private and open source, not loud or aggressive. The tagline in the app is "skip ads. open source."

The name is the idea: the episode as it was before anything was spliced into it. Good directions to explore:

- A single unbroken ribbon or audio waveform where a cut has healed seamlessly, with no visible seam.
- A strip of tape or a waveform with a small segment lifted out and the two ends joined cleanly.
- A play symbol drawn as one continuous line with no breaks.

Avoid:

- Scissors, blades, "no ads" signs, crossed-out dollar signs or anything that reads as anger at ads.
- Microphones, headphones and radio-tower clichés that every podcast app already uses.
- Anything close to the icon of opencast, the app Unspliced is forked from: an orange C-shaped open ring and a small dot on a navy glass disc. A different shape and a different colour story are required, because Apple rejects apps that look like copies of other apps.
- Text or letters in the icon.

## 1. App icon (Liquid Glass, Icon Composer)

Format: one Icon Composer document per colour variant (`.icon` folder: `icon.json` plus SVG layers on a 1024 × 1024 canvas). Today each icon has three layers. Keep that structure or simplify it:

| Layer | Role |
| --- | --- |
| `Background.svg` | Full-bleed colour or gradient (the primary icon sets this as the document fill instead) |
| `Glass-Disc.svg` | Optional glass shape behind the mark |
| `Mark.svg` | The symbol itself, as flat vector shapes with no baked-in shadows, highlights or blur (the system adds glass, specular and depth) |

Requirements:

- It must read at 29 pt in Settings and in a CarPlay grid. Use a bold silhouette and at most two main shapes.
- Provide the Default (light), Dark, Clear and Tinted appearances. In Tinted and Clear the mark must still read when it is rendered in a single colour.
- Nothing important within about 10% of the edges, because the system mask rounds the corners.

### Colour variants

The app offers nine icons in Settings › App Icon. The names stay, so keep each variant true to its name. One concept, recoloured:

| Option | File | Mood |
| --- | --- | --- |
| Ember (primary) | `AppIcon.icon` | The signature: warm and confident. Choose a hue that isn't opencast's orange-on-navy, for example coral on cream, or vermilion on deep plum |
| Ocean | `AppIconOcean.icon` | Deep blue |
| Sunset | `AppIconSunset.icon` | Orange-pink gradient |
| Honey | `AppIconHoney.icon` | Golden yellow |
| Rose | `AppIconRose.icon` | Pink |
| Violet | `AppIconViolet.icon` | Purple |
| Lagoon | `AppIconLagoon.icon` | Teal |
| Fern | `AppIconFern.icon` | Green |
| Abyss | `AppIconAbyss.icon` | Near-black, minimal |

Rename the layer file `OpenCast-Mark.svg` to `Mark.svg`, and the `"name"` entries in `icon.json` to "Mark".

### Preview images

Settings, share sheets and the About fallback show flat previews of each icon. For each variant, provide `AppIconPreview-<Name>-light@2x.png` (120 × 120), `@3x` (180 × 180) and the same two sizes for `-dark`. These are the icon rendered with the system mask applied, on a transparent background.

## 2. About screen hero (3D glass tile)

Settings › About shows the app icon as a physical object: a thick rounded-square glass tile, 0.12 m wide in scene units, centred at the origin and facing +Z. It turns on a turntable. Swiping or tapping "Turn Over" spins it 180° to show an engraved back face.

Deliverable: `UnsplicedGlassIcon.usdz`, which replaces `OpencastGlassIcon.usdz.`

- **Front (+Z):** the primary (Ember) icon, as a glass slab. The mark is inlaid or raised slightly off the surface so it catches light as the tile turns.
- **Back (−Z):** a frosted surface with engraved text that faces the camera after a half turn. The upstream credits on the back belong to opencast, so replace them. Suggested text: "Unspliced" on one line, then "built on opencast by Connor Larkin" in a smaller size. The engraving needs to stay readable in light and dark mode under one key light and one fill light, both from +Z.
- Physically based materials only. Keep the file under about 2 MB; the current one is 1.7 MB.
- No animation baked in, because the app drives the rotation.

The flat fallback (used when 3D can't load, and on first frame) is the Ember preview image, so it needs no separate artwork.

## 3. Optional: store and marketing pieces

- A 1024 × 1024 PNG of the primary icon with no transparency, for App Store Connect and the website.
- A 1200 × 630 social preview image with the icon, the name and "Podcasts that skip the ads" on a plain background.

## Hand-off checklist

- [ ] 9 × `.icon` documents (Ember is `AppIcon.icon`)
- [ ] 9 × 4 preview PNGs
- [ ] `UnsplicedGlassIcon.usdz`
- [ ] Each icon checked at 29 pt, 60 pt and 1024 pt, in Light, Dark, Clear and Tinted
- [ ] A side-by-side check against opencast's icon: no shared shape or palette

Once the art is in, update two references in the code: `SettingsAboutHeroModel.resourceName` (`OpencastGlassIcon` becomes `UnsplicedGlassIcon`) and the `accessibilityValue` text describing the engraved back in `SettingsAboutHeroSection.swift`.

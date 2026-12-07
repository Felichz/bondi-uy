GOAL:    a visitor to the portfolio or the README leaves knowing four things about BondiUY:
         a trip is planned at once, on the phone; the app compares the options for you, so you
         don't have to; it comes in many styles, light and dark; it has accessibility options.
         Then they open the demo.
OUTPUT:  HyperFrames, 1920 x 1200, 60 fps, no audio (it autoplays muted in the portfolio and README).
         Two variables: theme (light | dark) and look (map, the default | ambient).
TIME:    62.97 s
SPINE:   one real trip, Malvín (the demo's house) to Tres Cruces, in the real app in demo mode,
         recorded as continuous 60 fps takes (record_test.dart, encode.sh). Every screen is
         the app; nothing is drawn over it except the reading guide.
LOOK:    map: the app's own map of the trip, out of focus, behind the phone.
         ambient: the screen itself, blurred and enlarged, behind the phone.
         Display Bricolage Grotesque; accent #E0412F light, #FF6B57 dark (the bus-line red).
         The phone turns slightly in 3D (perspective 2600 px), never more than 8 degrees at rest.
SHOTS:
  0-3.9    The pain: "8 ways to get there. Which one is best?" over the options as a plain list.
  3.9-10   "Pick where you're going". The home; Tres Cruces is typed and the suggestion picked.
  10-12.5  "39 ms to plan the trip, on the phone", alone.
  12.5-24  "It compares them for you", alone, then a reading guide walks the options card:
           Choices, Verdict, Trade-off, one word beside the phone moving with the light.
           Then one tap on each choice button (arrives first, less walking).
  24-39.4  "It takes you there, step by step": the trip sped up, walk, wait, ride, walk, arrival.
  39.4-47  "Seven styles, light and dark": stills of the options in the seven styles of the
           edition and two of the other one, each wiping in from the top right, the name rolling.
  47-58    "Accessibility options": larger text, bold text, high contrast 7:1, switched on one by one.
  58.4-63  End card: the icon, "BondiUY", "Try the demo at bondiuy.medanolabs.com".
BANNED:  invented UI; text that drifts after landing; two things to read at once (each title
         holds alone before the next thing moves); the logo docked in a corner.
RENDER:  npx hyperframes@0.8.139 render --variables '{"theme":"light","look":"map"}' -o renders/x.mp4
README:  the film is web/film/bondiuy-film-{light,dark}.mp4, served by the demo site at
         bondiuy.medanolabs.com/film/ (a Worker asset: 25 MiB at most), from the map renders:
         ffmpeg -i x.mp4 -c:v libx264 -preset veryslow -crf 22 -pix_fmt yuv420p -movflags +faststart -an
         The README shows a poster (docs/readme/00-film-*.webp, the frame at 17.5 s) linked to it.

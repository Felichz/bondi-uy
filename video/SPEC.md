GOAL:    a visitor to the portfolio or the README leaves knowing three things about BondiUY:
         trips are planned on the phone at once, it comes in seven styles (light and dark),
         and it is built to be read by everyone. Then they open the demo.
OUTPUT:  HyperFrames, 1920 x 1080, 30 fps, no audio (it autoplays muted in the portfolio and README)
TIME:    28 s x 30 = 840 frames
SPINE:   one real trip, Malvín (the demo's house) to Plaza Independencia, in the real app
         (frames from video/capture_test.dart, demo mode, English). It is the same trip in
         every beat: planned, restyled, made accessible.
LOOK:    ground #C9DFF0, the river on the app's own map (flat, no texture); ink #111318;
         accent #E0412F (the bus-line red) only on "39 ms" and the end card mark;
         display Bricolage Grotesque 700 at 84 px, -2% tracking; body Bricolage 400 at 36 px.
         The medium is the product UI on a phone: bezel #111318, 14 px, radius 66 px,
         shadow 0 30px 60px rgba(17,19,24,0.18). No grain, no vignette.
OBJECTS: the phone (real screens only); the app icon (web/icons/Icon-512.png).
MOTION:  enter power3.out 0.5 s; screen changes are a top-to-bottom wipe of the new screen
         (clip-path inset, 0.45 s, power2.inOut), the way a theme repaints; camera pushes
         power2.inOut 0.6 s; titles wipe in from the left with a mask (0.5 s) and never move after.
SHOTS:
  0-60     Hook. Phone on the river ground, the demo home. Title "Pick where you're going".
  54-66    A touch on "Plaza Independencia".
  66-225   The options are there at once. "39 ms" lands; "Planned on the phone. No server."
           Push in 1.25x toward the options sheet, then back.
  225-465  Styles. The same screen repaints: Sunset, Mist, Summer, Jacaranda, Rain, Ticket,
           then Essential at night, Storm, Jacaranda at night. Title "Seven styles, light and dark",
           the style name under it changing with each wipe.
  465-705  Accessibility on the waiting step: read aloud (the step's own words), text at 200 %,
           high contrast 7:1, then the app's own accessibility settings.
  705-840  End card: the phone leaves, the icon lands, "BondiUY" wipes in,
           "Try the demo: bondiuy.medanolabs.com" holds 2.5 s.
BANNED:  dark void; glow; gradients; three cards; text that drifts after landing; everything
         fading up; invented UI (every screen is a capture of the app); the logo docked in a corner.
QA:      frames 30 (hook), 90 (options just landed), 150 (push-in, 39 ms readable), 300 and 420
         (two styles mid-hold), 520, 600, 660 (a11y), 800 (end card).

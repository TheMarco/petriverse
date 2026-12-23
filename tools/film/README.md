# Petriverse — Under Glass

[Watch the trailer](../../docs/petriverse-review/Petriverse-Under-Glass.mp4) · [Cover](../../docs/petriverse-review/Petriverse-Under-Glass.jpg)

The 43.63-second film is an 18-shot, 60 fps edit. The opening follows the cilia
back to Bellwether, then switches from the sundial alga to Mother. Two loops
show why the same gesture can feed the colony and free a trapped cell.
The last push into the Glass Regent cuts to the core of an evolved Mother.

## Footage

The close-ups use the project's animated Blender rigs in a dedicated Godot
scene. The camera, lighting, water, display text, staged encounters and
increased scale were created for this film. The rigs retain their game
textures, bone animation and passive motion. The cover has its own composition.

Frames 491–817 and 1309–1717 use the actual game with scripted input,
a moving crop and a hidden HUD. The first loop captures two food organisms.
The second clears an amoeba and frees one cell. The game is stepped at 60 Hz
with saving, preferences and playback audio disabled. The two captures print
their events and timestamps to the take logs. The score layers these sounds
and new instrumental parts over the game's Blue Deep track. Its 64 beats
at 88 BPM determine the cut points.

## Rebuild on the capture Mac

Start in the repository root. Use Python 3.14 with NumPy and Pillow, FFmpeg
with libx264 and the project's custom offscreen Godot. Allow 3 GB for an
isolated copy and frame sequences. These commands leave the project and its
import cache alone. The printed scratch path contains the frames for retakes.

~~~sh
set -eu
godot_capture=/Users/marcovhv/projects/GIT/godot/bin/offscreen/godot
work=$(mktemp -d /private/tmp/PetriFilm.XXXXXXXX)
echo "$work"
mkdir -p "$work/game/tests/film"
rsync -a --exclude=.godot prototype/ "$work/game/"
rsync -a tools/film/*.gd tools/film/*.gdshader "$work/game/tests/film/"
"$godot_capture" --headless --path "$work/game" --import --quit-after 1800 \
    --log-file "$work/import.log"

capture_under_glass() {
    "$godot_capture" --path "$work/game" --fixed-fps 60 --audio-driver Dummy \
        --quit-after "$3" --log-file "$work/$1.log" \
        --script res://tests/film/under_glass.gd -- --out="$work/$1" --take="$2"
    grep -F "UNDER GLASS COMPLETE $2 []" "$work/$1.log"
}
capture_under_glass gameplay game 960
capture_under_glass macros story 2200
capture_under_glass cover cover 95
python3.14 tools/film/score.py "$work/master.wav"
python3.14 tools/film/finish.py "$work"
python3.14 tools/film/finish.py "$work" --master --dest dist/trailers
python3.14 tools/film/finish.py "$work" --poster "$work/cover/00000.jpg"
~~~

A partial take can replace frames without rerunning the full shoot. For
example, run `capture_under_glass new_phages pick22,24 480` and add
`--retake new_phages` to either movie command. The rescue take can be
captured separately with `capture_under_glass rescue rescue 540`.
For quick framing checks, append `--draft --preview` after the take
argument in a fresh output folder. The encoder rejects draft resolutions.

Both movies use H.264, Rec. 709 and stereo 48 kHz AAC. The master has a
23 Mbps video ceiling and the sharing copy has a 10.5 Mbps ceiling. Each
is encoded directly from the same 2,618 source frames and audio mix.

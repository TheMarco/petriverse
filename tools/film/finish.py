"""Assemble consecutive frames without changing 60 Hz capture timing."""
import argparse
import subprocess
import tempfile
from pathlib import Path
from PIL import Image

FRAMES = 2618
DEST = Path(__file__).resolve().parents[2] / "docs/petriverse-review"
NAME = "Petriverse-Under-Glass"
# The game camera looks into brighter water. Keep the gestures legible and
# let only the highlights diffuse, leaving the glass filaments sharp.
GRADE = (
    "scale=iw:ih:in_range=pc:in_color_matrix=bt601:out_range=tv:out_color_matrix=bt709:"
    "flags=accurate_rnd+full_chroma_int,format=yuv444p,"
    "eq=contrast=1.033:brightness=0.007:saturation=1.075,"
    "eq=contrast=1.085:saturation=1.10:brightness=0.003:"
    "enable='between(n,491,817)+between(n,1309,1717)',split=2[dry][light];"
    "[light]scale=480:270:flags=area,format=gray,lut=y='clip((val-142)*2.05,0,255)',"
    "gblur=sigma=5.7:steps=2,scale=1920:1080:flags=bilinear,format=yuv444p[bloom];"
    "[dry][bloom]blend=c0_mode=screen:c0_opacity=0.14:c1_opacity=1:c2_opacity=1,"
    "format=yuv420p,setparams=range=tv:colorspace=bt709:color_primaries=bt709:color_trc=bt709"
)


def render(work, destination, retakes, master):
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        sources = [work / d for d in (*retakes, "macros", "gameplay")]
        for i in range(FRAMES):
            name = f"{i:05d}.jpg"
            src = next((d / name for d in sources if (d / name).is_file()), None)
            if not src:
                raise ValueError(f"No frame {name}")
            with Image.open(src) as jpg:
                if jpg.size != (1920,1080):
                    raise ValueError(f"Draft detected at {src}")
            (Path(tmp) / name).symlink_to(src)
        print("Verified", FRAMES, "source frames", flush=True)
        movie = destination / (NAME+("-Master.mp4" if master else ".mp4"))
        crf, peak, buffer = ("16","23M","46M") if master else ("18","10500k","21M")
        subprocess.run([
            "ffmpeg","-y","-loglevel","error","-xerror","-filter_threads","6",
            "-framerate","60","-i",f"{tmp}/%05d.jpg","-i",str(work/"master.wav"),
            "-vf",GRADE+",fade=t=out:st=42.956:d=0.64",
            "-c:v","libx264","-preset","fast","-threads","8","-crf",crf,"-maxrate",peak,
            "-bufsize",buffer,"-pix_fmt","yuv420p","-colorspace","bt709","-color_trc","bt709",
            "-color_primaries","bt709","-g","120","-c:a","aac","-b:a","256k","-ar","48000",
            "-metadata","title=Petriverse — Under Glass","-movflags","+faststart",str(movie)
        ],check=True)
        print(movie, movie.stat().st_size, "bytes")


def poster(frame, destination):
    subprocess.run(["ffmpeg","-v","error","-y","-i",str(frame),"-vf",
                    GRADE+",scale=in_color_matrix=bt709:out_color_matrix=bt601:out_range=pc,format=yuvj444p",
                    "-frames:v","1","-q:v","1",str(destination/(NAME+".jpg"))],check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("work",type=Path)
    parser.add_argument("--dest",type=Path,default=DEST)
    parser.add_argument("--retake",action="append",default=[],help="override frames with this take, first wins")
    parser.add_argument("--master",action="store_true",help="encode the high bitrate edit")
    parser.add_argument("--poster",type=Path,help="render the cover only, from this source frame")
    opts = parser.parse_args()
    opts.dest.mkdir(exist_ok=True,parents=True)
    if opts.poster:
        poster(opts.poster,opts.dest)
    else:
        render(opts.work.resolve(),opts.dest,opts.retake,opts.master)

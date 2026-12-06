"""Generate Google Play store images from the Doctor Yuvelirka logo JPG."""
from pathlib import Path

from PIL import Image

SRC = Path(__file__).resolve().parent / "image_fd1edd5.jpg"
OUT_ICON = SRC.parent / "play_icon_512.png"
OUT_FEATURE = SRC.parent / "play_feature_1024x500.png"
RESAMPLE = Image.Resampling.LANCZOS


def main() -> None:
    logo = Image.open(SRC).convert("RGB")

    icon = logo.resize((512, 512), RESAMPLE)
    icon.save(OUT_ICON, format="PNG", optimize=True)

    feature_w, feature_h = 1024, 500
    pad_y = 40
    max_content_h = feature_h - 2 * pad_y
    lw, lh = logo.size
    scale = min(feature_w / lw, max_content_h / lh)
    new_w = max(1, int(round(lw * scale)))
    new_h = max(1, int(round(lh * scale)))
    scaled = logo.resize((new_w, new_h), RESAMPLE)

    feature = Image.new("RGB", (feature_w, feature_h), (255, 255, 255))
    x = (feature_w - new_w) // 2
    y = (feature_h - new_h) // 2
    feature.paste(scaled, (x, y))
    feature.save(OUT_FEATURE, format="PNG", optimize=True)

    print(f"Source: {SRC} ({lw}x{lh})")
    print(f"Icon:   {OUT_ICON} ({icon.size[0]}x{icon.size[1]}, mode=RGB)")
    print(f"Feature: {OUT_FEATURE} ({feature.size[0]}x{feature.size[1]}, "
          f"logo {new_w}x{new_h} at ({x},{y}), pad_y top={y} bottom={feature_h - y - new_h})")


if __name__ == "__main__":
    main()
#!/usr/bin/env python3
"""System tray icon for a running sashi-umu game session."""

import argparse
import subprocess


def make_icon_image():
    from PIL import Image, ImageDraw

    image = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((4, 4, 60, 60), radius=12, fill=(30, 100, 200, 255))
    draw.rectangle((20, 20, 44, 44), fill=(255, 255, 255, 255))
    return image


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--unit", required=True)
    parser.add_argument("--id", required=True)
    parser.add_argument("--label", required=True)
    args = parser.parse_args()

    # Import pystray only after parsing: importing it initialises GTK, which
    # consumes GTK-style options such as --name/--title from sys.argv.
    import pystray

    def stop_session(icon, item):
        # The tray itself is part of the service cgroup and is stopped as
        # well once systemd terminates the whole session.
        subprocess.run(
            ["systemctl", "--user", "--no-block", "stop", args.unit],
            check=False,
        )
        icon.stop()

    icon = pystray.Icon(
        f"sashi-umu-{args.id}",
        make_icon_image(),
        f"{args.label} (running)",
        menu=pystray.Menu(
            pystray.MenuItem(f"Stop {args.label}", stop_session),
        ),
    )
    icon.run()


if __name__ == "__main__":
    main()

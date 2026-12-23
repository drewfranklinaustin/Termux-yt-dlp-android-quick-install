#!/data/data/com.termux/files/usr/bin/bash

# Request storage permissions and wait until the ~/storage directory is created
termux-setup-storage
echo "Waiting for storage permission..."
while [ ! -d ~/storage ]; do
    sleep 1
done

# Configure North America mirror and update packages
ln -sfn "$PREFIX/etc/termux/mirrors/north_america" "$PREFIX/etc/termux/chosen_mirrors"
echo "deb https://termux.dev stable main" > "$PREFIX/etc/apt/sources.list"
pkg update && pkg upgrade -y -o Dpkg::Options::="--force-confnew"
pkg install python python-yt-dlp ffmpeg deno -y

# Prompt user for storage choice (reads directly from /dev/tty so piped runs don't skip)
echo ""
echo "Select your storage configuration:"
echo "1) Internal Storage (/storage/emulated/0)"
echo "2) SD Card Auto-Detect (with Internal Storage fallback)"
read -r -p "Choose an option (1-2): " storage_choice </dev/tty
storage_choice="${storage_choice//$'\r'/}"

SETUP_NOTE=""

if [ "$storage_choice" = "2" ]; then
    SD_CARD=$(readlink ~/storage/external-1 2>/dev/null | cut -d'/' -f3)
    BASE_DIR="${SD_CARD:+/storage/$SD_CARD}"
    BASE_DIR="${BASE_DIR:-/storage/emulated/0}"

    if ! mkdir -p ~/bin "$BASE_DIR/Music" "$BASE_DIR/Movies" 2>/dev/null; then
        BASE_DIR="/storage/emulated/0"
        mkdir -p ~/bin "$BASE_DIR/Music" "$BASE_DIR/Movies"
        SETUP_NOTE="Note: SD card root write blocked. Fell back to internal storage ($BASE_DIR)."
    fi

    cat << 'INNER' > ~/bin/termux-url-opener
#!/data/data/com.termux/files/usr/bin/bash
export PATH="$HOME/.local/bin:$PATH"

SD_CARD=$(readlink ~/storage/external-1 2>/dev/null | cut -d'/' -f3)
BASE_DIR="${SD_CARD:+/storage/$SD_CARD}"
BASE_DIR="${BASE_DIR:-/storage/emulated/0}"
FALLBACK_MSG=""

if ! mkdir -p "$BASE_DIR/Music" "$BASE_DIR/Movies" 2>/dev/null; then
    BASE_DIR="/storage/emulated/0"
    mkdir -p "$BASE_DIR/Music" "$BASE_DIR/Movies"
    FALLBACK_MSG="Note: SD card root write blocked. Saved to internal storage ($BASE_DIR)."
fi

URL="$1"
if [ -z "$URL" ]; then
    read -r -p "Paste YouTube URL: " URL </dev/tty
fi

echo "Saving to: $BASE_DIR"
echo "1) Stream in VLC"
echo "2) Download Audio (MP3)"
echo "3) Download Video (MP4)"
read -r -p "Choose an option (1-3): " choice </dev/tty
choice="${choice//$'\r'/}"

case "$choice" in
    2)
        yt-dlp -x --audio-format mp3 --embed-thumbnail --add-metadata -P "$BASE_DIR/Music" -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -r -p "Error! Press Enter..." </dev/tty
        ;;
    3)
        yt-dlp -f "bestvideo[ext=mp4]+bestaudio[ext=m4a]/best[ext=mp4]/best" --merge-output-format mp4 --embed-metadata -P "$BASE_DIR/Movies" -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -r -p "Error! Press Enter..." </dev/tty
        ;;
    *)
        STREAM_URL=$(yt-dlp -f "best[ext=mp4]/best" -g "$URL")
        [ -n "$STREAM_URL" ] && am start -a android.intent.action.VIEW -d "$STREAM_URL" -n org.videolan.vlc/org.videolan.vlc.gui.video.VideoPlayerActivity || read -r -p "Error! Press Enter..." </dev/tty
        ;;
esac

[ -n "$FALLBACK_MSG" ] && echo "$FALLBACK_MSG"
echo "Operation Complete"
INNER

else
    mkdir -p ~/bin /storage/emulated/0/Music /storage/emulated/0/Movies

    cat << 'INNER' > ~/bin/termux-url-opener
#!/data/data/com.termux/files/usr/bin/bash
export PATH="$HOME/.local/bin:$PATH"

URL="$1"
if [ -z "$URL" ]; then
    read -r -p "Paste YouTube URL: " URL </dev/tty
fi

echo "1) Stream in VLC"
echo "2) Download Audio (MP3)"
echo "3) Download Video (MP4)"
read -r -p "Choose an option (1-3): " choice </dev/tty
choice="${choice//$'\r'/}"

case "$choice" in
    2)
        yt-dlp -x --audio-format mp3 --embed-thumbnail --add-metadata -P /storage/emulated/0/Music -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -r -p "Error! Press Enter..." </dev/tty
        ;;
    3)
        yt-dlp -f "bestvideo[ext=mp4]+bestaudio[ext=m4a]/best[ext=mp4]/best" --merge-output-format mp4 --embed-metadata -P /storage/emulated/0/Movies -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -r -p "Error! Press Enter..." </dev/tty
        ;;
    *)
        STREAM_URL=$(yt-dlp -f "best[ext=mp4]/best" -g "$URL")
        [ -n "$STREAM_URL" ] && am start -a android.intent.action.VIEW -d "$STREAM_URL" -n org.videolan.vlc/org.videolan.vlc.gui.video.VideoPlayerActivity || read -r -p "Error! Press Enter..." </dev/tty
        ;;
esac

echo "Operation Complete"
INNER
fi

# Set permissions, symlinks, and shell aliases
chmod +x ~/bin/termux-url-opener
ln -sf ~/bin/termux-url-opener "$PREFIX/bin/yt"
touch ~/.bashrc
grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' ~/.bashrc || echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
grep -qxF 'alias up="pkg update && pkg upgrade -y"' ~/.bashrc || echo 'alias up="pkg update && pkg upgrade -y"' >> ~/.bashrc
source ~/.bashrc

[ -n "$SETUP_NOTE" ] && echo "$SETUP_NOTE"
echo "Setup Complete"

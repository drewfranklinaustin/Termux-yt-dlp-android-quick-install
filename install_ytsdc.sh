#!/data/data/com.termux/files/usr/bin/bash
termux-setup-storage && sleep 2
ln -sfn "$PREFIX/etc/termux/mirrors/north_america" "$PREFIX/etc/termux/chosen_mirrors"
echo "deb https://termux.dev stable main" > "$PREFIX/etc/apt/sources.list"
pkg update && pkg upgrade -y -o Dpkg::Options::="--force-confnew"
pkg install python python-yt-dlp ffmpeg deno -y

SD_CARD=$(readlink ~/storage/external-1 2>/dev/null | cut -d'/' -f3)
BASE_DIR="${SD_CARD:+/storage/$SD_CARD}"
BASE_DIR="${BASE_DIR:-/storage/emulated/0}"
SETUP_NOTE=""

if ! mkdir -p ~/bin "$BASE_DIR/Music" "$BASE_DIR/Movies" 2>/dev/null; then
    BASE_DIR="/storage/emulated/0"
    mkdir -p ~/bin "$BASE_DIR/Music" "$BASE_DIR/Movies"
    SETUP_NOTE="Note: SD card root write blocked. Fell back to internal storage ($BASE_DIR)."
fi

cat << 'INNER' > ~/bin/termux-url-opener
#!/data/data/com.termux/files/usr/bin/bash
export PATH="$HOME/.local/bin:$PATH"

# Automatically detect SD card ID; fall back to internal storage if missing or blocked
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
    read -p "Paste YouTube URL: " URL
fi

echo "Saving to: $BASE_DIR"
echo "1) Stream in VLC"
echo "2) Download Audio (MP3)"
echo "3) Download Video (MP4)"
read -p "Choose an option (1-3): " choice

case "$choice" in
    2)
        yt-dlp -x --audio-format mp3 --embed-thumbnail --add-metadata -P "$BASE_DIR/Music" -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -p "Error! Press Enter..."
        ;;
    3)
        yt-dlp -f "bestvideo[ext=mp4]+bestaudio[ext=m4a]/best[ext=mp4]/best" --merge-output-format mp4 --embed-metadata -P "$BASE_DIR/Movies" -o "%(artist,uploader)s - %(title)s.%(ext)s" "$URL" || read -p "Error! Press Enter..."
        ;;
    *)
        STREAM_URL=$(yt-dlp -f "best[ext=mp4]/best" -g "$URL")
        [ -n "$STREAM_URL" ] && am start -a android.intent.action.VIEW -d "$STREAM_URL" -n org.videolan.vlc/org.videolan.vlc.gui.video.VideoPlayerActivity || read -p "Error! Press Enter..."
        ;;
esac

[ -n "$FALLBACK_MSG" ] && echo "$FALLBACK_MSG"
echo "Operation Complete"
INNER

chmod +x ~/bin/termux-url-opener
ln -sf ~/bin/termux-url-opener $PREFIX/bin/yt
touch ~/.bashrc
grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' ~/.bashrc || echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
grep -qxF 'alias up="pkg update && pkg upgrade -y"' ~/.bashrc || echo 'alias up="pkg update && pkg upgrade -y"' >> ~/.bashrc
source ~/.bashrc
[ -n "$SETUP_NOTE" ] && echo "$SETUP_NOTE"
echo "Setup Complete"

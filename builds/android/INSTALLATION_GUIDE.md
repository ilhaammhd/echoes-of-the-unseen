# ECHOES OF THE UNSEEN — Android Installation & Play Guide

Welcome to **ECHOES OF THE UNSEEN** (`v1.1.0`, ARM64 Android Release Build). This guide explains how to download the APK from Slack, install it safely on your Android phone or tablet, and play both **Single-Player** and **Local Wi-Fi Multiplayer** with friends.

---

## 1. Download the APK from Slack

1. Open the Slack channel or Direct Message where `ECHOES_OF_THE_UNSEEN.apk` was shared.
2. Tap the file attachment **`ECHOES_OF_THE_UNSEEN.apk`** and choose **Download** (or tap the download icon in the top-right corner).
3. Wait for the download to finish. Android saves the file into your device's **Downloads** folder (visible in the **Files** / **My Files** app).

---

## 2. Allow Installation from Slack or Your Files App

Because this build is shared directly with friends rather than through the Google Play Store, Android will ask you to allow installation from the app you use to open the APK:

1. Tap the downloaded **`ECHOES_OF_THE_UNSEEN.apk`** from your notification shade, Slack, or the **Files -> Downloads** folder.
2. If Android displays a prompt such as *"For your security, your phone currently isn't allowed to install unknown apps from this source"*:
   - Tap **Settings** on the prompt.
   - Toggle **Allow from this source** **ON** (for **Slack** or **Files / My Files**, whichever you opened the APK from).
   - Tap the **Back** button to return to the installer.
3. Tap **Install**.
4. *(Optional)* After installation finishes, you may turn **Allow from this source** back **OFF** under **Settings -> Apps -> Special app access -> Install unknown apps**.
5. If Google Play Protect shows a *"Unrecognized app developer"* dialog (normal for self-signed private friend builds), tap **More details -> Install anyway**.

---

## 3. Launch the Game

1. Tap **Open** on the installation confirmation screen, or locate the **ECHOES OF THE UNSEEN** icon (`Room 404` fractured mirror emblem) in your app drawer.
2. The game launches automatically in **Landscape** fullscreen mode with dark atmospheric audio and multi-touch controls enabled:
   - **Left side of screen**: Virtual analog thumbstick to walk.
   - **Right side of screen**: Drag to look around in first-person 3D.
   - **Bottom-right button**: Contextual **Interact** button (highlights when looking at an object such as the Telephone, Mirror, Door, Journal, Clock, Radio, or Photograph).
   - **Top-right buttons**: **MENU** (pause/settings) and **ROLE & VOTE** (during Multiplayer).

### Single-Player Mode (100% Offline)
- Tap **New Game** to enter Room 404 without needing Wi-Fi or mobile data.
- Your progress saves automatically after interactions and loop transitions; tap **Continue** on your next launch to resume.

---

## 4. Connect with Friends Using Local Wi-Fi Multiplayer (2–5 Players)

All players must be connected to the **same local Wi-Fi network** (no internet account or cloud server is required).

### Hosting a Game (1 Player)
1. From the Main Menu, tap **Multiplayer -> Host Game**.
2. Enter your **Display Name**, choose **Max Players (2–5)**, keep **Port `7777`**, and note the generated **Room Code**.
3. Tap **Start Local Wi-Fi Server**.
4. Share the displayed **Host Local IPv4** (for example `192.168.1.42`), **Port (`7777`)**, and **Room Code** with your friends.

### Joining a Game (1–4 Friends)
1. From the Main Menu, tap **Multiplayer -> Join Game**.
2. Enter your **Display Name**.
3. If your Wi-Fi router permits LAN broadcast, tap the host's session under **Detected Wi-Fi Sessions** to auto-fill the IP, Port, and Room Code.
4. Otherwise, manually type the **Host IPv4**, **Port (`7777`)**, and optional **Room Code**, then tap **Connect to Host**.
5. Once connected to the lobby, tap **Mark Ready**.
6. Once all connected players are marked **READY**, the Host taps **Start Match**.

### Playing a Deception Round
- Each player privately receives one of five hidden roles (**Observer**, **Witness**, **Manipulator**, **Protector**, **Unknown**). Tap **ROLE & VOTE** at any time to review your role, private clues, and discussion feed.
- Inspect objects around Room 404, compare testimonies during **Discussion**, issue formal **Accusations**, and cast your ballot during **Voting** to unmask the Manipulator.

---

## 5. Known Device Compatibility & Limitations

- **Architecture**: Built exclusively for **64-bit ARM (`arm64-v8a`)** Android devices. Very old 32-bit-only (`armeabi-v7a`) phones and x86 emulators are not supported.
- **Minimum Android Version**: **Android 5.0 (API 21)** or newer (targeting Android 14 / API 34) with **OpenGL ES 3.0** (`GL Compatibility` renderer).
- **Performance Tuning**: Defaults to the **Balanced** profile (60 FPS target, shadows disabled). On older or budget phones, open **Settings -> Mobile & Graphics** and select **Low — Battery Saver (75% Scale, 30 FPS)**.
- **Wi-Fi Router Isolation**: Public/guest Wi-Fi networks with *AP / Client Isolation* block peer-to-peer local multiplayer traffic. Use a home Wi-Fi network or a phone's local mobile hotspot.
- **Host Disconnect**: Because multiplayer is host-authoritative on the Host's device, if the Host closes the app or disconnects from Wi-Fi, the match ends and clients return to the Main Menu. Mid-match reconnection is not supported in this version.

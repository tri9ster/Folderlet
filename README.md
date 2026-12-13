# <img src="site/images/app-icon.png" alt="" width="32" height="32"> Folderlet

English | [日本語](README.ja.md)

Website: https://tri9ster.github.io/Folderlet/

<img src="assets/main.jpg" alt="The Folderlet menu in the menu bar. The Pictures folder is open, showing Folder Actions, a subfolder, and image files with small thumbnails as icons. A file's submenu shows Open, Open With, a large preview, and the file's kind, size, and dates." width="720">

A menu bar app for macOS that lets you browse the folders you use often, right from the menu bar.
Open subfolders as submenus, preview files, and open a folder in Finder or Terminal without going through Finder first.

It provides folder browsing in submenus, file previews, icons (image files show their own thumbnail), Folder Actions (open in Finder or Terminal, copy, paste, and move),
and settings for what to show and how to sort it.
The app's screens are available in English and Japanese.

## Requirements

- macOS 26.2 or later (Mac with Apple silicon or Intel)

## Installation

1. Download `Folderlet-<version>.dmg` from [Releases](../../releases) and open it.
2. Drag Folderlet to the Applications folder.

### Opening it for the first time (macOS blocks it)

This app is not notarized by Apple (the author is not a member of Apple's paid Developer Program).
macOS blocks it the first time you open it and each time you install a new version. Open it as follows.

1. Double-click Folderlet in the Applications folder.
2. When you see '"Folderlet.app" Not Opened', click "Done" (do not click "Move to Trash").
3. Open System Settings and choose "Privacy & Security".

   <img src="assets/privacy-security.en.svg" alt="System Settings. Choose Privacy &amp; Security in the sidebar (step 3), then click Open Anyway in the Security section (step 4)." width="560">

4. Near the bottom, in the "Security" section, you will see '"Folderlet.app" was blocked to protect your Mac.'
   Click "Open Anyway" next to it and enter your Mac password.
5. If macOS asks again, click "Open Anyway".

### Installing a new version

1. Quit Folderlet (menu bar icon → "Quit Folderlet").
2. Drag the app from the new dmg to the Applications folder to replace it.
3. Follow "Opening it for the first time" again. Your folders and settings are kept.

## Usage

When the app opens, a folder icon appears in the menu bar. It has no Dock icon
(it appears only while the Settings window or "About Folderlet" is open).

### Adding folders

- Click the menu bar icon and choose "Add Folder…", then select a folder.
- Or drag a folder from Finder onto the menu bar icon.

Folderlet reads and writes only inside the folders you add here.
The first time you add a folder, macOS asks whether Folderlet may send notifications (used to tell you that a folder was added).

### The menu

| Item | Description |
| --- | --- |
| Your folders | Each folder opens a submenu with its contents. Subfolders open further submenus |
| Add Folder… | Adds a folder |
| Settings… (⌘,) | Opens the Settings window |
| About Folderlet | Shows the version |
| Quit Folderlet (⌘Q) | Quits the app |

In a folder's submenu:

- Subfolders come first, in name order. Files follow below a separator, in the sort order you choose in Settings.
- Each submenu is read again every time you open it, so changes made in Finder show up right away.
- When a folder has more items than "Max items", the rest is shown as "… N more files" (or folders).
  Click it to open Settings with the "Max items" field selected.
- "Empty folder" means the folder has nothing to show. "Access denied" means the app can't read it.

### File previews

Hold the pointer over a file to open its submenu.

- **Open**: opens the file with its default app.
- **Open With**: lists up to 15 apps that can open the file.
- A preview of the file, with its kind, size, and creation and modification dates.
- **Reveal in Finder**: shows the file in Finder.

### Folder Actions

Each folder's submenu has "Folder Actions" at the top (or bottom; see Settings).

| Item | Description |
| --- | --- |
| Open This Folder | Opens the folder in Finder |
| New Terminal at Folder | Opens a new Terminal window at the folder |
| New Terminal Tab at Folder | Opens a new Terminal tab at the folder (or a new window if the tab can't be opened) |
| Copy | Puts the folder on the clipboard. You can paste it in Finder |
| Copy "name" as Pathname | Puts the folder's path on the clipboard as text |
| Paste Here (Copy) | Copies the files on the clipboard into this folder |
| Move Here | Moves the files on the clipboard into this folder |
| Remove from Folderlet | Shown only for the folders you added. Removes the folder from the menu (the folder itself is not deleted) |

Paste and Move ask you to confirm first. If a file with the same name already exists, you choose "Overwrite" or "Keep Both" (adds " 2", " 3", … to the name).
They are available only when the clipboard has files (for example, after "Copy" in Finder).

## Settings

Open it with "Settings…" in the menu. Changes are saved and applied right away.

<img src="assets/settings0.png" alt="The General tab of Folderlet Settings: Language, Max items (a slider and a number field), Show files, Show icons, Show hidden files, Browse package contents, Show Folder Actions, and Folder Actions position." width="480">

**General**

| Item | Description | Default |
| --- | --- | --- |
| Language | System, English, or 日本語 | System |
| Max items | 5–1024. Use the slider or type a number. Applies to folders and files separately | 20 |
| Show files | When off, only folders are shown | On |
| Show icons | Shows an icon before each name. Image files show a small thumbnail of the image | On |
| Show hidden files | Shows names that start with "." | Off |
| Browse package contents | Lets you open apps and other packages like folders | Off |
| Show Folder Actions | | On |
| Folder Actions position | Top or Bottom | Top |
| Launch at login | Opens the app when you log in | Off |
| Show file size, Show modification date | Shown after each file name | Off |
| Sort order | Name, date modified (newest or oldest first), or size (largest or smallest first). Applies to files | Name |
| Preview width | 120–1024 pt | 512 pt |

**Folders**: the folders you added. The trash button removes a folder from the menu right away, without asking (the folder itself is not deleted).

<img src="assets/settings1.png" alt="The Folders tab: a list of registered folders, each with a trash button." width="480">

**Exclude**: names that are never shown, for both folders and files (exact match).
The list starts with `.Trash`, `.DS_Store`, `.git`, `__pycache__`, and other system names. Symbolic links are never shown.

<img src="assets/settings2.png" alt="The Exclude tab: a list of excluded names such as .Trash, .DS_Store, and .git, and a field to add a name." width="480">

## Privacy

- Folderlet does not connect to the internet. It does not collect or send any data.
- It runs in the macOS App Sandbox and can open only the folders you add.
- The settings and the list of folders stay on your Mac (see below).

## Uninstalling

1. Quit Folderlet.
2. Move Folderlet in the Applications folder to the Trash.
3. To also delete the settings and the list of folders, delete `~/Library/Containers/io.github.tri9ster.Folderlet` in Finder
   (in Finder, choose Go → Go to Folder… and enter `~/Library/Containers`).
4. If Folderlet remains in "Login Items" in System Settings, remove it.

## Limitations

- Right-click menus and searching inside the menu are not available (macOS menus don't allow them).

## Building from source

You need Xcode 27 (the app uses a macOS 27 API when it runs on macOS 27). In Terminal, go to the folder of this repository and run:

```bash
xcodebuild -project Folderlet.xcodeproj -scheme Folderlet -configuration Release build
open ~/Library/Developer/Xcode/DerivedData/Folderlet-*/Build/Products/Release/Folderlet.app
```

You can build without `Config/Signing.xcconfig`. In that case the app is ad-hoc signed.
To sign with your own certificate, copy `Config/Signing.xcconfig.example` to `Config/Signing.xcconfig` and edit it.

## Disclaimer and license

- The author is not liable for any damage resulting from the use of this app.
- Paste Here and Move Here change files on your Mac, and "Overwrite" replaces the existing file. Keep backups of important files.
- This app comes with no warranty that it works or that it fits your purpose.
- Whether to open the app with "Open Anyway" is your own decision. The source code is public.
- Answers to questions, bug fixes, and support for new versions of macOS are not promised. Distribution may stop without notice.
- This app is made by an individual and is not affiliated with Apple Inc. Apple, Mac, macOS, and Finder are trademarks of Apple Inc.
- MIT License. See [LICENSE](LICENSE) for details.

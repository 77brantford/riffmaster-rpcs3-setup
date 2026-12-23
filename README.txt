Rock Band 3 Deluxe - Riffmaster (Xbox) Installer
================================================

Unofficial. Not affiliated with or endorsed by Harmonix, PDP, Microsoft, Sony,
RPCS3 or the Rock Band 3 Deluxe team. No game files are included.

SETUP:
  1. Have RPCS3 and your own copy of Rock Band 3 (BLUS30463) ready, ideally
     together in one folder such as "Rock Band" on your Desktop.
     You need an internet connection the first time you run this.
  2. Double-click "Install Riffmaster Setup.bat" (click Yes on the admin prompt).
     It will:
       - find RPCS3 automatically, or ask you to pick the folder
       - download and install ViGEmBus + RB4InstrumentMapper from their official
         GitHub pages if they're missing (it asks first)
       - set RPCS3 Player 1 to the Riffmaster guitar (backs up old config first)
       - apply your Rock Band 3 RPCS3 settings
       - point RPCS3 at your Rock Band 3 disc folder
       - check Deluxe is installed (tells you which .pkg to install if not)
       - remove the "Microsoft GameInput" add-on if it's installed
         (it makes the mapper see the guitar but send nothing to the game)
       - set RPCS3 Player 1 as a Guitar Hero guitar (blue/yellow frets matched),
         with Overdrive on View, tilt, and D-pad Left/Right
       - put "RB3 Deluxe (Riffmaster)" on your desktop
  3. RPCS3 itself needs the Microsoft Visual C++ 2015-2022 x64 redistributable.
     If rpcs3.exe won't open on a fresh Windows, install that first.

PLAYING:
  Turn the guitar on (dongle plugged in) and double-click "RB3 Deluxe (Riffmaster)".
  The black window waits for the guitar, then opens RPCS3. Leave it open while
  you play - it closes the mapper when you quit RPCS3.
  If a game or the Xbox app reinstalls Microsoft GameInput, the launcher notices
  and removes it again (click Yes on the admin prompt).

GOOD TO KNOW:
  - The RB3 settings send the game's online traffic to a custom server
    (45.33.44.103). To change that, edit "IP swap list" in
    files\config_BLUS30463.yml before running the setup.
  - The RB3 settings name an NVIDIA RTX 3050. If you have a different graphics
    card, pick yours in RPCS3's settings for Rock Band 3.

CREDITS:
  RB4InstrumentMapper by TheNathannator - github.com/TheNathannator/RB4InstrumentMapper
  ViGEmBus by Nefarius                  - github.com/nefarius/ViGEmBus

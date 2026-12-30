# Self-Signer

**Self-Signer by Nahiyan Islam Joy**

A simple Windows tool that lets anyone create a self-signed certificate and digitally sign any `.exe` file with a custom publisher name.

[![Self-Signer](https://i.postimg.cc/QBCxwsh7/Messenger-creation-9620F874-A54A-46A1-9F46-A395003950FF.jpg)](https://postimg.cc/QBCxwsh7)

🌐 **Website / full instructions:** https://thejsurfer.github.io/signtool/

---

## ⚡ Quick Start (PowerShell)

Open PowerShell and run this one command:

```powershell
irm https://raw.githubusercontent.com/TheJSurfer/signtool/main/install.ps1 | iex
```

This downloads `signtool.bat` to `%LOCALAPPDATA%\signtool` and starts it right away. To run it again later, double-click `signtool.bat` in that folder, or just run the command again to get the latest version.

---

## Features

- Completely free and easy to use
- No installation required
- Works with any `.exe` file
- Creates a self-signed certificate automatically
- Interactive and beginner-friendly
- Clean and simple interface

---

## How to Use

1. Run the Quick Start command above (or download `signtool.bat` and double-click it)
2. Enter your desired **Publisher / Developer Name**
3. Paste the full path of the `.exe` file you want to sign
4. Press Enter

That’s it! Your file will be signed.

---
## Example

Enter Publisher / Developer Name: Nahiyan Islam Joy

Enter full path of the .exe file: C:\Users\Saiful\Desktop\MyApp.exe



---

## Important Notes

- This tool creates a **self-signed** certificate.
- Other users’ computers will still show a SmartScreen warning (this is normal for self-signed certificates).
- To make the signature trusted on your own PC, you need to manually trust the certificate.

---

## Requirements

- Windows 10 / 11
- PowerShell (already included in Windows)

---

## Disclaimer

This tool is provided for educational and personal use only.  
Use it responsibly. The developer is not responsible for any misuse.

---

## Author

**Nahiyan Islam Joy**

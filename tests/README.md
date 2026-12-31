# Trying it without a Microsoft 365

`mock` is a stand-in for Microsoft's module with made-up apps and people in it, so you can see what the script does without signing in to anything. It also stops the script if it ever tries to do more than look.

```powershell
$env:PSModulePath = "$PWD\tests\mock;$env:PSModulePath"
.\Get-EmailApps.ps1
```

Use a new PowerShell window for this and close it after.

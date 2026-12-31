# Who can read your email?

A PowerShell script that lists the apps that can read, send or change email in your company's Microsoft 365.

People connect apps to their work email all the time and forget about them. Some of those apps can still get in even after the person changes their password.

**It only looks.** It doesn't change your settings, remove apps or open anybody's email.

## What you need

- PowerShell 5.1 or 7
- A Microsoft 365 account that can see your company's apps, like Global Reader
- Microsoft's sign-in module: `Install-Module Microsoft.Graph.Authentication -Scope CurrentUser`

## Run it

Use the same PowerShell window you installed the module in. PowerShell 5.1 and 7 keep their modules in different places, so one can't see what you installed in the other.

```powershell
Set-ExecutionPolicy -Scope Process RemoteSigned
Unblock-File .\Get-EmailApps.ps1
.\Get-EmailApps.ps1
```

The first two lines tell Windows it's fine to run this one. The first only lasts until you close the window.

Leave out Microsoft's own apps and save a copy you can open in Excel:

```powershell
.\Get-EmailApps.ps1 -HideMicrosoft -CsvPath .\email-apps.csv
```

The first time, Microsoft asks you to approve one permission, `Directory.Read.All`, for its own app called Microsoft Graph Command Line Tools. An admin may have to do that part. You can leave "Consent on behalf of your organization" unchecked. That approval stays in your Microsoft 365 until you remove it, and it's the only thing left behind.

## Reading the list

| It says | It means |
|---|---|
| Every mailbox | The app gets in by itself, with nobody signed in. Look at these first. |
| Anybody who signs in to it | An admin approved it for the whole company. It can only get to the mailboxes that person can. |
| Somebody's address | That person has it connected to their own email. |
| Not verified | Microsoft hasn't confirmed who made it. That doesn't make it bad, but find out what it is. |
| Change inbox rules | It can make rules, including ones that forward or hide mail. |

Don't know what one is? Ask around before you remove it. It could be what your scanner or your backups run on.

## What it won't show you

- An app that says "Every mailbox" might be held to fewer than that in Exchange. The script can't see those limits.
- Apps that were only given access inside Exchange (RBAC for Applications) aren't listed.
- People who can open somebody else's mailbox, forwarding rules and old app passwords are different checks.

## Before you use it

I made this for myself and I'm sharing it in case it helps. It's free, there's no warranty, and I can't promise updates since I work a full-time job. Read it before you run it. If it's useful, take it and change whatever you want.

More at [heldtide.com](https://heldtide.com).

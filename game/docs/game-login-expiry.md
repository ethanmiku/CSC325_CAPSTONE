# Remembering the game login

The backend gives the game token a 12-hour lifetime. On Windows, GameAuth uses Windows Data Protection under the current user account to encrypt the session. The cache includes the token, the account ID, the backend URL, and the expiration timestamp. On startup, GameAuth restores the remaining time for the same backend. Disconnecting, expiry, and server rejection clear the cache. On Android, Godot uses its built-in Java bridge to encrypt the session with an AES-GCM key in Android Keystore. The encrypted file lives in the app's no-backup directory. Both platforms use the same session expiry and cleanup logic. Other platforms use the in-memory session.

## Session rules for Windows and Android

- The backend issues a token valid for 12 hours from account connection. Closing and reopening the game preserves the time left on that token. Quit to Title also keeps the session.
- Log Out in the game or Disconnect on the title screen clears the saved session on that device. The next launch asks the player to connect.
- An expired session is discarded at launch or during play. If the server rejects the current token during a request, the game clears the stored session and asks the player to reconnect. A network failure or access denial alone does not mean the token expired.
- Restore the session only for the backend that issued it. If the saved session is missing or unreadable, let the player connect normally.
- Use the existing account-link endpoints and token expiry in the database. Each tester signs in once on their own device. No manual database changes are needed.


## Windows manual check

1. Run the game on Windows from the title screen and complete Connect Account.
2. Exit the game completely and launch it again. The title screen should show the account as connected.
3. Disconnect the account from the title screen, or select Log Out in the game. Exit and launch again. The title screen should ask you to connect.

## Android manual check

1. Install an APK from this branch and connect an account.
2. Force-stop Blackwood Manor from Android app settings and reopen it. The title screen should show the account as connected.
3. Disconnect, force-stop, and reopen again. The title screen should ask you to connect.

Author: Codex, with direction from rosaj21.

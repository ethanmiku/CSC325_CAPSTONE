extends "res://services/game_auth/session_store.gd"
## Stores the session encrypted for the current Windows user.

const POWERSHELL_SCRIPT := """
$ErrorActionPreference = 'Stop'
try {
    Add-Type -AssemblyName System.Security
    $operation = [Console]::ReadLine()
    $bytes = [Convert]::FromBase64String([Console]::ReadLine())
    $scope = [Security.Cryptography.DataProtectionScope]::CurrentUser
    if ($operation -eq 'protect') {
        $result = [Security.Cryptography.ProtectedData]::Protect($bytes, $null, $scope)
    } else {
        $result = [Security.Cryptography.ProtectedData]::Unprotect($bytes, $null, $scope)
    }
    [Console]::WriteLine([Convert]::ToBase64String($result))
} catch {
    [Console]::WriteLine('')
}
"""

func _transform(operation: String, encoded: String) -> String:
	if encoded.is_empty():
		return ""
	var executable := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var script := Marshalls.raw_to_base64(POWERSHELL_SCRIPT.to_utf16_buffer())
	var process := OS.execute_with_pipe(executable, ["-NoProfile", "-NonInteractive", "-EncodedCommand", script])
	if process.is_empty():
		return ""
	var pipe: FileAccess = process["stdio"]
	# Pass the credential through stdin so it never appears in process arguments.
	if not pipe.store_string(operation + "\n" + encoded + "\n"):
		OS.kill(process["pid"])
		return ""
	return pipe.get_line().strip_edges()

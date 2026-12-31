# PowerShell script to read .env and run Flutter with --dart-define
# Usage: .\run_flutter.ps1 [-Device w|c|e|a] [-- <extra flutter args>]
# Devices: w=windows (default), c=chrome, e=edge, a/p/phone=android

param(
    [string]$Device = "windows"
)

# Map short input to full device name
switch ($Device.ToLower()) {
    'w' { $Device = 'windows' }
    'c' { $Device = 'chrome' }
    'e' { $Device = 'edge' }
    { $_ -in 'a', 'p', 'phone' } { $Device = 'android' }
}

# If device is 'android', try to detect the first connected Android device
if ($Device -eq 'android') {
    $adbOutput = & adb devices | Select-Object -Skip 1 | Where-Object { $_ -match 'device$' }
    if ($adbOutput) {
        $Device = ($adbOutput -split '\s+')[0]
        Write-Host "Detected Android device: $Device"
    } else {
        Write-Warning "No Android device detected via ADB. Passing 'android' as device ID."
    }
}

# Path to your .env file
$envFile = ".env"
if (-not (Test-Path $envFile)) {
    Write-Error ".env file not found. Please create a .env file in the project root.`nRequired variables:`n  SUPABASE_URL=`n  SUPABASE_KEY="
    exit 1
}

# Pass only the two values the app needs: .env can also hold database passwords
$appVariables = "SUPABASE_URL", "SUPABASE_KEY"
$dartDefineArgs = Get-Content $envFile |
    Where-Object { $_ -match '^\s*[^#\s].*=' } |
    ForEach-Object {
        $name, $value = ($_ -split '=', 2).Trim()
        if ($name -in $appVariables) { "--dart-define=$name=$value" }
    }

if (@($dartDefineArgs).Count -ne $appVariables.Count) {
    Write-Error "SUPABASE_URL and SUPABASE_KEY must each be in .env, once."
    exit 1
}

# Flutter from the PATH, or the one installed with FVM
$flutter = "flutter"
if (-not (Get-Command $flutter -ErrorAction SilentlyContinue)) {
    $flutter = "$PSScriptRoot\.fvm\versions\stable\bin\flutter.bat", "$HOME\fvm\versions\stable\bin\flutter.bat" |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $flutter) {
        Write-Error "Flutter not found: neither in the PATH, nor installed with FVM (fvm install stable)."
        exit 1
    }
}

# Run flutter using argument array (safe, no injection risk)
Write-Host "Running: flutter run -d $Device with --dart-define arguments from .env (values hidden)"
& $flutter run -d $Device @dartDefineArgs

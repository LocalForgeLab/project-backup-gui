$script:SleepGuardTypeDef = @'
using System;
using System.Runtime.InteropServices;

public static class SleepGuardNative {
    private const uint ES_CONTINUOUS = 0x80000000u;
    private const uint ES_SYSTEM_REQUIRED = 0x00000001u;

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint SetThreadExecutionState(uint esFlags);

    public static bool Enable() {
        return SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED) != 0;
    }

    public static bool Disable() {
        return SetThreadExecutionState(ES_CONTINUOUS) != 0;
    }
}
'@

function Initialize-SleepGuard {
    if (-not ('SleepGuardNative' -as [type])) {
        Add-Type -TypeDefinition $script:SleepGuardTypeDef -ErrorAction Stop
    }
}

function Enable-SleepPrevention {
    try {
        Initialize-SleepGuard
        return [SleepGuardNative]::Enable()
    } catch {
        return $false
    }
}

function Disable-SleepPrevention {
    try {
        if ('SleepGuardNative' -as [type]) {
            return [SleepGuardNative]::Disable()
        }
        return $true
    } catch {
        return $false
    }
}

$script:PowerEventSub = $null
$script:PowerResumeFlag = $false

function Register-PowerMonitor([string]$StatusLogPath) {
    $script:PowerResumeFlag = $false
    try {
        $action = {
            $mode = [string]$EventArgs.Mode
            if ($mode -eq 'Suspend') {
                $script:PowerResumeFlag = $true
                if ($Event.MessageData) {
                    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
                    try { Add-Content -LiteralPath $Event.MessageData -Value "[$ts] [경고] 강제 절전 진입 감지" -Encoding UTF8 } catch {}
                }
            } elseif ($mode -eq 'Resume') {
                $script:PowerResumeFlag = $true
                if ($Event.MessageData) {
                    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
                    try { Add-Content -LiteralPath $Event.MessageData -Value "[$ts] [안내] 절전 복귀 감지" -Encoding UTF8 } catch {}
                }
            }
        }
        $script:PowerEventSub = Register-ObjectEvent -InputObject ([Microsoft.Win32.SystemEvents]) `
            -EventName 'PowerModeChanged' -Action $action -MessageData $StatusLogPath
    } catch {}
}

function Unregister-PowerMonitor {
    if ($null -ne $script:PowerEventSub) {
        try { Unregister-Event -SubscriptionId $script:PowerEventSub.Id -ErrorAction SilentlyContinue } catch {}
        $script:PowerEventSub = $null
    }
}

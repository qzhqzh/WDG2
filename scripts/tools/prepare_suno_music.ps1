param(
	[string]$FfmpegPath = ""
)

$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$musicRoot = Join-Path $projectRoot "assets\audio\music"

if ([string]::IsNullOrWhiteSpace($FfmpegPath)) {
	$knownCandidates = @(
		"C:\Program Files\ywzh_launcher\ywzh_extreme\Engine\Binaries\Win64Release\ffmpeg.exe"
	)
	$pathCommand = Get-Command ffmpeg -ErrorAction SilentlyContinue
	if ($null -ne $pathCommand) {
		$knownCandidates += $pathCommand.Source
	}
	$FfmpegPath = $knownCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}

if ([string]::IsNullOrWhiteSpace($FfmpegPath) -or -not (Test-Path -LiteralPath $FfmpegPath)) {
	throw "FFmpeg not found. Pass its full path with -FfmpegPath."
}

function Export-GameMusicLoop {
	param(
		[string]$SourceName,
		[string]$OutputName,
		[double]$StartSec,
		[double]$EndSec,
		[double]$CrossfadeSec,
		[double]$GainDb
	)

	$sourcePath = Join-Path $musicRoot $SourceName
	$outputPath = Join-Path $musicRoot $OutputName
	if (-not (Test-Path -LiteralPath $sourcePath)) {
		throw "Missing source master: $sourcePath"
	}
	if ($EndSec -le $StartSec + $CrossfadeSec) {
		throw "Loop range is too short for its crossfade: $OutputName"
	}

	$bodyEndSec = $EndSec - $CrossfadeSec
	$headEndSec = $StartSec + $CrossfadeSec
	# Independent decoders avoid an asplit back-pressure stall on Suno's VBR MP3s.
	$filterGraph = "[0:a]atrim=start=$StartSec`:end=$bodyEndSec,asetpts=PTS-STARTPTS[body];" +
		"[1:a]atrim=start=$bodyEndSec`:end=$EndSec,asetpts=PTS-STARTPTS[tail];" +
		"[2:a]atrim=start=$StartSec`:end=$headEndSec,asetpts=PTS-STARTPTS[head];" +
		"[tail][head]acrossfade=d=$CrossfadeSec`:c1=qsin`:c2=qsin[bridge];" +
		"[body][bridge]concat=n=2`:v=0`:a=1,volume=$($GainDb)dB[out]"

	Write-Host "Preparing $OutputName from $SourceName"
	& $FfmpegPath -hide_banner -loglevel warning -y `
		-i $sourcePath -i $sourcePath -i $sourcePath `
		-filter_complex $filterGraph -map "[out]" -vn -ar 48000 `
		-c:a libvorbis -q:a 6 $outputPath
	if ($LASTEXITCODE -ne 0) {
		throw "FFmpeg failed while preparing $OutputName"
	}
}

# The source performances settle near 65.2 BPM. Two bars (about 7.362 s)
# give the tail enough musical context to merge into the opening phrase.
$twoBarCrossfadeSec = 7.362

# B keeps its restrained dawn introduction for the title/preparation state.
# Leading and trailing encoder silence are removed before the loop is built.
Export-GameMusicLoop `
	-SourceName "wandai_tianque_dawn_b.mp3" `
	-OutputName "wandai_tianque_menu_loop.ogg" `
	-StartSec 0.450 `
	-EndSec 205.000 `
	-CrossfadeSec $twoBarCrossfadeSec `
	-GainDb -2.02

# A enters after its long ambient opening so an active wave starts with motion.
# The fading outro is excluded, leaving 44 measured bars of defense music.
Export-GameMusicLoop `
	-SourceName "wandai_tianque_dawn_a.mp3" `
	-OutputName "wandai_tianque_battle_loop.ogg" `
	-StartSec 29.448 `
	-EndSec 191.411 `
	-CrossfadeSec $twoBarCrossfadeSec `
	-GainDb -3.35

Write-Host "Prepared Suno game loops in $musicRoot"

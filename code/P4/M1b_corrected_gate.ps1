# Run at the repository root, after both corrected matched fits finish.
$ErrorActionPreference='Stop'
$gate='outputs/P4/resources/implementation_resource_gate.txt'
if(Test-Path -LiteralPath $gate) {throw 'Existing resource gate preserved; inspect before repeating'}
$memory=@()
foreach($label in @('matched_baseline','external_sd')) {
 $path="outputs/P4/ExternalSD_6416/$label"
 if(-not (Test-Path -LiteralPath "$path/status.txt")) {throw "Incomplete fit: $label"}
 $diag=Import-Csv -LiteralPath "$path/diagnostics.csv"
 $progress=Import-Csv -LiteralPath "$path/progress.csv" | Select-Object -Last 1
 if(@($diag | Where-Object pass -ne 'TRUE').Count -or [int]$progress.draws_per_chain -lt 4000) {
  throw "Matched fit convergence criteria not met: $label"
 }
 $memory+=@(Import-Csv -LiteralPath "$path/memory_samples.csv")
}
foreach($proof in @('outputs/P4/ExternalSD_6416/implementation_gate.txt',
                   'outputs/P4/rerun_audit/data_change_audit.json')) {
 if(-not (Test-Path -LiteralPath $proof)) {throw "Missing implementation/input audit: $proof"}
}
$peak=($memory | ForEach-Object {[double]$_.working_set_MB} | Measure-Object -Maximum).Maximum
$free=(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1024
if($free -lt ($peak*1.5+2048)) {throw 'Insufficient free RAM under conservative planning rule'}
New-Item -ItemType Directory -Force -Path (Split-Path $gate) | Out-Null
@(
 'IMPLEMENTATION AND RESOURCE GATE: PASS for this corrected-data execution',
 'Corrected quoted-name raw-source, historical SD, Gaussian and covariance checks were run before fitting.',
 '400-game smoke passes implementation/replay checks; short-chain convergence not claimed.',
 'Both corrected matched full fits meet all parameter/derived Rhat, ESS and MCSE criteria.',
 'The former gate with historical simulation/timing claims is not reused.',
 "Measured matched full-run sampled peak aggregate working set MiB: $peak",
 "Current free physical MiB: $free",
 'Full6489 has only 1.14% more rows. Run sequentially with the same four-worker glm sampler.',
 'Original priors/constant tau retained. Wrappers stop after a checkpoint if free physical RAM drops below 2GB.',
 'This evidence is from current matched full runs, not new simulation coverage or a new 2000-game pilot.'
) | Set-Content -LiteralPath $gate -Encoding utf8
Get-Content -LiteralPath $gate

# Lance les tests Flutter AU SERVEUR (jamais au poste) : le dossier est envoye, puis `flutter test` tourne dans un
# conteneur jetable (image myiafactory/agent, SDK Flutter de l'hote monte en lecture seule, memoire et disque bornes,
# systeme de fichiers en lecture seule). Usage : .\outils\tests_serveur.ps1 [fichier_ou_dossier_de_test]
# Reglages du poste (hors depot) : ~/MyIAFactory/serveurs.json (hote, utilisateur, cle).
param([string]$Cible = "test", [switch]$Analyser)
$ErrorActionPreference = "Stop"
$srv = (Get-Content "$HOME\MyIAFactory\serveurs.json" -Raw | ConvertFrom-Json)[0]
$ssh = @("-i", $srv.cle, "-o", "BatchMode=yes", "$($srv.utilisateur)@$($srv.hote)")
$id = "fm-admin-" + [guid]::NewGuid().ToString("N").Substring(0, 8)
$racine = Split-Path -Parent $PSScriptRoot
$tar = Join-Path $env:TEMP "$id.tar.gz"
Push-Location $racine
try {
    & "$env:SystemRoot/System32/tar.exe" --exclude=./build --exclude=./.dart_tool --exclude=./.git --exclude=./android/.gradle --exclude=./android/build --exclude=./android/app/build -czf $tar .
    scp -i $srv.cle -o BatchMode=yes $tar "$($srv.utilisateur)@$($srv.hote):/tmp/$id.tar.gz" | Out-Null
} finally { Pop-Location; Remove-Item $tar -ErrorAction SilentlyContinue }
if ($Cible -notmatch '^[A-Za-z0-9_./-]+$') { throw "cible refusee" }
$commande = if ($Analyser) { "flutter analyze" } else { "flutter test $Cible" }
$distant = @"
set -u
D=`$HOME/admin-app-tests/$id; mkdir -p `$D/projet && tar -xzf /tmp/$id.tar.gz -C `$D/projet && rm -f /tmp/$id.tar.gz
mkdir -p `$D/up `$D/work
sudo -n docker volume create --driver local --opt type=overlay --opt device=overlay   --opt "o=lowerdir=`$HOME/flutter-sdk,upperdir=`$D/up,workdir=`$D/work" fl-$id >/dev/null
sudo -n docker run --rm --name $id --memory 4g --cpus 3 --pids-limit 512 --read-only   --tmpfs /tmp:rw,size=2g --tmpfs /maison:rw,size=3g,exec,uid=`$(id -u),gid=`$(id -g)   -u `$(id -u):`$(id -g) --mount type=volume,src=fl-$id,dst=/opt/flutter-sdk -v `$D/projet:/projet:rw -w /projet   -e HOME=/maison -e PUB_CACHE=/maison/pub -e CI=true -e FLUTTER_SUPPRESS_ANALYTICS=true   -e PATH=/opt/flutter-sdk/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin   --entrypoint bash myiafactory/agent:latest -c 'git config --global --add safe.directory /opt/flutter-sdk; flutter pub get >/dev/null && $commande'
CODE=`$?; sudo -n docker volume rm -f fl-$id >/dev/null; sudo -n rm -rf `$D; exit `$CODE
"@
$distant = $distant -replace "`r", ""
& ssh @ssh $distant
exit $LASTEXITCODE

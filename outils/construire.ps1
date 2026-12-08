# Construit l'APK AU SERVEUR (conteneur jetable, SDK Flutter et SDK Android de l'hote en copie sur ecriture) puis le
# rapatrie dans build\app\outputs\flutter-apk\app-debug.apk. Signature de debug (installation par adb, pas de magasin).
# Reglages du poste (hors depot) : ~/MyIAFactory/serveurs.json. Aucun jeton ni adresse de service n'entre dans l'APK.
$ErrorActionPreference = "Stop"
$srv = (Get-Content "$HOME\MyIAFactory\serveurs.json" -Raw | ConvertFrom-Json)[0]
$id = "fm-admin-apk-" + [guid]::NewGuid().ToString("N").Substring(0, 6)
$racine = Split-Path -Parent $PSScriptRoot
$tar = Join-Path $env:TEMP "$id.tar.gz"
Push-Location $racine
try {
    & "$env:SystemRoot/System32/tar.exe" --exclude=./build --exclude=./.dart_tool --exclude=./.git --exclude=./android/.gradle -czf $tar .
    scp -i $srv.cle -o BatchMode=yes $tar "$($srv.utilisateur)@$($srv.hote):/tmp/$id.tar.gz" | Out-Null
} finally { Pop-Location; Remove-Item $tar -ErrorAction SilentlyContinue }
$distant = @"
set -u
D=`$HOME/admin-app-tests/$id; mkdir -p `$D/projet `$D/fup `$D/fwork `$D/aup `$D/awork `$D/maison
tar -xzf /tmp/$id.tar.gz -C `$D/projet && rm -f /tmp/$id.tar.gz
sudo -n docker volume create --driver local --opt type=overlay --opt device=overlay --opt "o=lowerdir=`$HOME/flutter-sdk,upperdir=`$D/fup,workdir=`$D/fwork" fl-$id >/dev/null
sudo -n docker volume create --driver local --opt type=overlay --opt device=overlay --opt "o=lowerdir=`$HOME/android-sdk,upperdir=`$D/aup,workdir=`$D/awork" an-$id >/dev/null
sudo -n docker run --rm --name $id --memory 6g --cpus 4 --pids-limit 1024 \
  -u `$(id -u):`$(id -g) --mount type=volume,src=fl-$id,dst=/opt/flutter-sdk --mount type=volume,src=an-$id,dst=/opt/android-sdk \
  -v `$D/projet:/projet:rw -v `$D/maison:/maison:rw -w /projet \
  -e HOME=/maison -e PUB_CACHE=/maison/pub -e GRADLE_USER_HOME=/maison/gradle -e ANDROID_HOME=/opt/android-sdk -e ANDROID_SDK_ROOT=/opt/android-sdk \
  -e JAVA_TOOL_OPTIONS=-Duser.home=/maison -e CI=true -e FLUTTER_SUPPRESS_ANALYTICS=true \
  -e PATH=/opt/flutter-sdk/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  --entrypoint bash myiafactory/agent:latest -c 'git config --global --add safe.directory /opt/flutter-sdk; flutter pub get >/dev/null && flutter build apk --debug 2>&1 | tail -40'
CODE=`$?
[ -f `$D/projet/build/app/outputs/flutter-apk/app-debug.apk ] && cp `$D/projet/build/app/outputs/flutter-apk/app-debug.apk /tmp/$id.apk
sudo -n docker volume rm -f fl-$id an-$id >/dev/null; sudo -n rm -rf `$D; exit `$CODE
"@
$distant = $distant -replace "`r", ""
& ssh -i $srv.cle -o BatchMode=yes "$($srv.utilisateur)@$($srv.hote)" $distant
$sortie = Join-Path $racine "build\app\outputs\flutter-apk"
New-Item -ItemType Directory -Force $sortie | Out-Null
scp -i $srv.cle -o BatchMode=yes "$($srv.utilisateur)@$($srv.hote):/tmp/$id.apk" (Join-Path $sortie "app-debug.apk")
ssh -i $srv.cle -o BatchMode=yes "$($srv.utilisateur)@$($srv.hote)" "rm -f /tmp/$id.apk"
Write-Host "APK : $sortie\app-debug.apk"
Write-Host "Installer : adb install -r `"$sortie\app-debug.apk`""

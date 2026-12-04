#!/bin/sh
# rebuilds the z-push config from the .dist files on every start.
# ZP_<NAME> env vars override define('<NAME>', ...) in config.php or backend/imap/config.php.
set -eu

Z=/usr/share/z-push
MAIN=$Z/config.php
IMAP=$Z/backend/imap/config.php
cp $MAIN.dist $MAIN
cp $IMAP.dist $IMAP

if [ -z "${ZP_IMAP_SERVER:-}" ] || [ -z "${ZP_SMTP_HOST:-}" ]; then
  echo "z-push: set ZP_IMAP_SERVER and ZP_SMTP_HOST (e.g. imap.gmail.com and ssl://smtp.gmail.com)" >&2
  exit 1
fi

# defaults
: "${ZP_TIMEZONE:=${TZ:-UTC}}"
: "${ZP_BACKEND_PROVIDER:=BackendIMAP}"
: "${ZP_USE_CUSTOM_REMOTE_IP_HEADER:=HTTP_X_FORWARDED_FOR}"
: "${ZP_PING_HIGHER_BOUND_LIFETIME:=900}"
: "${ZP_IMAP_PORT:=993}"
: "${ZP_IMAP_OPTIONS:=/ssl/norsh}"
: "${ZP_IMAP_FOLDER_CONFIGURED:=true}"
: "${ZP_IMAP_FOLDER_SENT:=Sent}"
: "${ZP_IMAP_FOLDER_DRAFT:=Drafts}"
: "${ZP_IMAP_FOLDER_TRASH:=Trash}"
: "${ZP_IMAP_FOLDER_SPAM:=Junk}"
: "${ZP_IMAP_FOLDER_ARCHIVE:=Archive}"
: "${ZP_IMAP_SMTP_METHOD:=smtp}"
export ZP_TIMEZONE ZP_BACKEND_PROVIDER ZP_USE_CUSTOM_REMOTE_IP_HEADER ZP_PING_HIGHER_BOUND_LIFETIME \
  ZP_IMAP_SERVER ZP_IMAP_PORT ZP_IMAP_OPTIONS ZP_IMAP_FOLDER_CONFIGURED ZP_IMAP_FOLDER_SENT \
  ZP_IMAP_FOLDER_DRAFT ZP_IMAP_FOLDER_TRASH ZP_IMAP_FOLDER_SPAM ZP_IMAP_FOLDER_ARCHIVE ZP_IMAP_SMTP_METHOD

# apply ZP_* vars, php does the quoting
php -r '
$files = $argv; array_shift($files);
foreach (getenv() as $k => $v) {
    if (strpos($k, "ZP_") !== 0 || strpos($k, "ZP_SMTP_") === 0) continue;
    $name = substr($k, 3);
    if (preg_match("/^-?\d+$/", $v) || in_array(strtolower($v), ["true","false"]) || preg_match("/^LOGLEVEL_[A-Z]+$/", $v)) {
        $lit = strtolower($v) === "true" || strtolower($v) === "false" ? strtolower($v) : $v;
    } else {
        $lit = var_export($v, true);
    }
    $hit = false;
    foreach ($files as $f) {
        $src = file_get_contents($f);
        $re = "/^(\s*)define\(\s*[\x27\"]" . preg_quote($name, "/") . "[\x27\"]\s*,.*?\);/m";
        $new = preg_replace_callback($re, function($m) use ($name, $lit) { return $m[1] . "define(\x27$name\x27, $lit);"; }, $src, 1, $n);
        if ($n) { file_put_contents($f, $new); $hit = true; break; }
    }
    fwrite(STDERR, $hit ? "z-push: set $name\n" : "z-push: WARNING unknown define $name (ignored)\n");
}
' "$MAIN" "$IMAP"

# smtp uses the same login the phone sends
SMTP_HOST="$ZP_SMTP_HOST"
SMTP_PORT="${ZP_SMTP_PORT:-465}"
php -r '
$f = $argv[1];
$p = var_export(["host" => $argv[2], "port" => (int)$argv[3], "auth" => true,
                 "username" => "imap_username", "password" => "imap_password"], true);
$src = file_get_contents($f);
$src = preg_replace("/^\\\$imap_smtp_params = array\(\);/m", "\$imap_smtp_params = $p;", $src, 1, $n);
if (!$n) { fwrite(STDERR, "z-push: WARNING could not set SMTP params\n"); }
file_put_contents($f, $src);
' "$IMAP" "$SMTP_HOST" "$SMTP_PORT"

php -l "$MAIN" >/dev/null && php -l "$IMAP" >/dev/null

echo ok > /var/www/html/healthz.txt
mkdir -p /var/lib/z-push /var/log/z-push
chown -R www-data:www-data /var/lib/z-push /var/log/z-push

exec docker-php-entrypoint "$@"

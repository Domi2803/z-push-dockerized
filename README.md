# z-push-dockerized

[z-push](https://github.com/Z-Hub/Z-Push) (exchange activesync) with the imap backend, packaged as a ready to run docker image. this repo makes it easy to host with a docker image, config through env vars, weekly builds for amd64 and arm64 and an unraid template.

works with any imap/smtp mail account (gmail, icloud, your own server, whatever).
lets you add it to ios mail as an exchange account so you get push, because apple still hasnt bothered to implement that for gmail since google killed exchange sync for it in 2013....

image is `ghcr.io/domi2803/z-push-dockerized:latest`, its rebuilt weekly against the latest z-push release.
the only change to z-push itself is a small patch in `patches/` that caches the imap message list (without it the first sync of a big mailbox takes hours) and fixes mails getting missed by push when they arrive while the idle connection is being set up.

in ios mail add an exchange account, server is wherever you host this, username and password are your normal mail login (for gmail use an app password).
nothing is stored in the container, it just passes the login through to imap and smtp.

config is done with env vars, any `ZP_<NAME>` overrides the matching z-push define. you need at least `ZP_IMAP_SERVER` and `ZP_SMTP_HOST` (like `imap.gmail.com` and `ssl://smtp.gmail.com`).
folder names default to `Sent`, `Drafts`, `Trash`, `Junk`, `Archive`. for gmail they depend on your gmail language, german accounts use `[Google Mail]/Gesendet`, `[Google Mail]/Papierkorb` and so on instead of `[Gmail]/Sent Mail`. check with an imap `LIST` if unsure.

run it with something like `docker run -d -p 8080:80 -e ZP_IMAP_SERVER=imap.gmail.com -e ZP_SMTP_HOST=ssl://smtp.gmail.com -v zpush:/var/lib/z-push ghcr.io/domi2803/z-push-dockerized` and put it behind a reverse proxy with https.

for unraid you can use the template file `z-push.xml`, its set up for gmail.

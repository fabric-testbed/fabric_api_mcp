# Site-local nginx locations

`nginx/default.conf` includes every `*.conf` file in this folder inside its HTTPS
`server` block. Git ignores those files, so a deployment can add its own locations
(for example a token-checked ingest endpoint) without editing a tracked file, and
`git pull` stays clean.

```nginx
# nginx/locations.d/example.conf
location = /example {
    if ($http_authorization != "Bearer <token>") { return 401; }
    proxy_pass http://some-service:8080/;
}
```

- A file here may hold a secret, such as a bearer token: `chmod 600` it. nginx reads it
  as root, so that is enough.
- Keep them to `location` blocks (and other directives valid in a `server` block).
- After adding or changing one: `docker compose exec nginx openresty -t`, then
  `docker compose exec nginx openresty -s reload`.

Host-specific mounts, such as a certificate kept outside the checkout, belong in
`docker-compose.override.yml` (also git-ignored). Compose replaces a mount that targets
the same container path, so the override can point `/etc/ssl/public.pem` elsewhere:

```yaml
services:
  nginx:
    volumes:
      - /root/cert/site.pem:/etc/ssl/public.pem
      - /root/cert/site.key:/etc/ssl/private.pem
```

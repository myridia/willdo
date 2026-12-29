# Manual sync test (CouchDB)

Use these values in Willdo Settings to test sync against a real CouchDB server.

- Host: `<couchdb-host>`
- Database: `<database-name>`
- Username: `<username>`
- Password: `<password>`

Notes:
- Use `https://` for remote servers.
- Plain `http://` is only accepted for localhost/local-network addresses.
- After changing server/database, Willdo resets the sync cursor on the next sync.
- Use **Remove Server Settings** to clear saved server config from the device.

# Storage (Postgres)

| I need to... | Script |
|---|---|
| Find out what's using the space | `database-and-table-sizes.sql` |
| Work out which column makes a table big | `column-size.sql` |

Deleting rows doesn't shrink a table in PostgreSQL. Vacuum marks the space as reusable for new rows in that table, but the file stays the same size. To give space back to the OS you need `VACUUM FULL` (locks the table for the whole time, so it's an outage) or the `pg_repack` extension (does it online). See `../06-Vacuum-And-Maintenance`.

Large values over about 2 KB are compressed and stored out of line in the table's TOAST table, which is why `toast_size` can be bigger than the table itself.

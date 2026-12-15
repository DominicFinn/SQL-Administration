# Replication (Postgres)

| I need to... | Script |
|---|---|
| Check replica lag and find replication slots holding WAL | `replication-health.sql` |

The most common replication problem I've seen isn't lag, it's an abandoned replication slot. Someone tears down a replica or a CDC tool (Debezium, DMS and so on) and leaves its slot behind. The primary keeps every WAL file the slot hasn't consumed until the disk fills up. The slot also holds back vacuum.

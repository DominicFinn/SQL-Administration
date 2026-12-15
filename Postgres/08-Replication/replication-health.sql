/*
  Replication health

  Use this when: checking streaming replicas are keeping up, or WAL is piling
  up on disk.

  Run on the primary:
    1. Connected replicas and how far behind each one is, in bytes and time.
    2. Replication slots and how much WAL each is holding back. An inactive slot
       holding lots of WAL will eventually fill the disk. If its consumer is
       gone for good, drop it: SELECT pg_drop_replication_slot('slot_name');
       On PG 13+, max_slot_wal_keep_size puts a cap on how much WAL a slot can hold.

  Run on a replica:
    3. How far behind this replica is.

  Needs: PostgreSQL 10+, pg_monitor or superuser.
*/

-- 1. Replicas (on the primary)
SELECT
    application_name,
    client_addr,
    state,
    sync_state,
    pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)) AS replay_lag_size,
    write_lag,
    flush_lag,
    replay_lag
FROM pg_stat_replication;

-- 2. Slots (on the primary)
SELECT
    slot_name,
    slot_type,
    database,
    active,
    pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS wal_held
FROM pg_replication_slots
ORDER BY pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn) DESC NULLS LAST;

-- 3. Lag (on a replica)
-- SELECT pg_is_in_recovery(),
--        now() - pg_last_xact_replay_timestamp() AS replay_delay,
--        pg_size_pretty(pg_wal_lsn_diff(pg_last_wal_receive_lsn(), pg_last_wal_replay_lsn())) AS receive_vs_replay;
-- replay_delay grows when the primary is idle too, so check it alongside the byte lag.

PARITY REPORT (TEST vs docs/1v1/_live-inventory.json)
target ref (masked): nsku...cs

PUBLIC PARITY OK
MANAGED DRIFT (accepted, not edited): 79 items in 4 categories
PARITY NOT OK: 79 diffs

Category counts (live inventory vs TEST catalog):
  extensions: live=6 test=6 diffs=0
  schemas: live=10 test=10 diffs=0
  tables: live=1719 test=1719 diffs=1
  constraints: live=782 test=782 diffs=0
  indexes: live=570 test=570 diffs=0
  sequences: live=9 test=9 diffs=0
  enums: live=47 test=47 diffs=0
  functions: live=434 test=434 diffs=23
  triggers: live=34 test=34 diffs=0
  views: live=6 test=6 diffs=0
  policies: live=152 test=152 diffs=0
  table_grants: live=3751 test=3702 diffs=49
  publication_tables: live=12 test=12 diffs=0
  cron_jobs: live=2 test=0 diffs=0
  storage_buckets: live=6 test=6 diffs=0
  default_acl (public): live=0 test=6 diffs=6

Accepted diffs (not counted): PG/supabase_vault minor extension versions; the 2 lecture cron jobs; bucket timestamps; pg_temp schemas filtered both sides; dated realtime partitions excluded both sides; managed template drift counted on the MANAGED DRIFT line above.

Diffs (79):
  [tables] realtime.schema_migrations.inserted_at :: DIFFERS fields=column_default
  [functions] realtime.send(payload jsonb, event text, topic text, private boolean) :: DIFFERS fields=def_md5
  [functions] storage.allow_any_operation(expected_operations text[]) :: DIFFERS fields=proacl
  [functions] storage.allow_only_operation(expected_operation text) :: DIFFERS fields=proacl
  [functions] storage.can_insert_object(bucketid text, name text, owner uuid, metadata jsonb) :: DIFFERS fields=proacl
  [functions] storage.enforce_bucket_lifecycle_service_role() :: DIFFERS fields=proacl
  [functions] storage.enforce_bucket_name_length() :: DIFFERS fields=proacl
  [functions] storage.enforce_versioning_status_transition() :: DIFFERS fields=proacl
  [functions] storage.extension(name text) :: DIFFERS fields=proacl
  [functions] storage.filename(name text) :: DIFFERS fields=proacl
  [functions] storage.foldername(name text) :: DIFFERS fields=proacl
  [functions] storage.get_common_prefix(p_key text, p_prefix text, p_delimiter text) :: DIFFERS fields=proacl
  [functions] storage.get_size_by_bucket(noncurrent_versions text, delete_markers text) :: DIFFERS fields=proacl
  [functions] storage.list_multipart_uploads_with_delimiter(bucket_id text, prefix_param text, delimiter_param text, max_keys integer, next_key_token text, next_upload_token text, raw_prefix_param text) :: DIFFERS fields=proacl
  [functions] storage.list_objects_with_delimiter(_bucket_id text, prefix_param text, delimiter_param text, max_keys integer, start_after text, next_token text, sort_order text, noncurrent_versions text, delete_markers text, next_token_archived_at timestamp with time zone, next_token_version text) :: DIFFERS fields=proacl
  [functions] storage.operation() :: DIFFERS fields=proacl
  [functions] storage.protect_bucket_control_columns() :: DIFFERS fields=proacl
  [functions] storage.protect_delete() :: DIFFERS fields=proacl
  [functions] storage.search(prefix text, bucketname text, limits integer, levels integer, offsets integer, search text, sortcolumn text, sortorder text, noncurrent_versions text, delete_markers text) :: DIFFERS fields=proacl
  [functions] storage.search_by_timestamp(p_prefix text, p_bucket_id text, p_limit integer, p_level integer, p_start_after text, p_sort_order text, p_sort_column text, p_sort_column_after text, noncurrent_versions text, delete_markers text, p_start_after_version text) :: DIFFERS fields=proacl
  [functions] storage.search_v2(prefix text, bucket_name text, limits integer, levels integer, start_after text, sort_order text, sort_column text, sort_column_after text, noncurrent_versions text, delete_markers text, start_after_archived_at timestamp with time zone, start_after_version text, start_after_is_continuation boolean) :: DIFFERS fields=proacl
  [functions] storage.update_updated_at_column() :: DIFFERS fields=proacl
  [functions] vault.create_secret(new_secret text, new_name text, new_description text, new_key_id uuid) :: DIFFERS fields=def_md5
  [functions] vault.update_secret(secret_id uuid, new_secret text, new_name text, new_description text, new_key_id uuid) :: DIFFERS fields=def_md5
  [table_grants] realtime.messages_2026_11_25.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_25.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_26.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_27.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_28.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_29.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_11_30.postgres.UPDATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.DELETE :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.INSERT :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.REFERENCES :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.SELECT :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.TRIGGER :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.TRUNCATE :: MISSING on TEST
  [table_grants] realtime.messages_2026_12_01.postgres.UPDATE :: MISSING on TEST
  [default_acl] S|{postgres=rwU/postgres,anon=rwU/postgres,authenticated=rwU/postgres,service_ro :: EXTRA on TEST
  [default_acl] S|{postgres=rwU/supabase_admin,anon=rwU/supabase_admin,authenticated=rwU/supabas :: EXTRA on TEST
  [default_acl] f|{postgres=X/postgres,anon=X/postgres,authenticated=X/postgres,service_role=X/p :: EXTRA on TEST
  [default_acl] f|{postgres=X/supabase_admin,anon=X/supabase_admin,authenticated=X/supabase_admi :: EXTRA on TEST
  [default_acl] r|{postgres=arwdDxtm/postgres,anon=arwdDxtm/postgres,authenticated=arwdDxtm/post :: EXTRA on TEST
  [default_acl] r|{postgres=arwdDxtm/supabase_admin,anon=arwdDxtm/supabase_admin,authenticated=a :: EXTRA on TEST

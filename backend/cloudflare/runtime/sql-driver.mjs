/** Cloudflare SQLite binding adapter. SQL is internal static SQL, not supplied by clients. */
const binding = value => ArrayBuffer.isView(value)
  ? value.buffer.slice(value.byteOffset, value.byteOffset + value.byteLength)
  : value;

export function durableSqlDriver(storage) {
  const sql = storage.sql;
  const query = (statement, args) => sql.exec(statement, ...args.map(binding));
  return {
    // The shared schema consists exclusively of static single-statement DDL.
    exec: ddl => { for (const statement of ddl.split(';')) if (statement.trim()) sql.exec(statement); },
    get: (statement, ...args) => query(statement,args).toArray()[0],
    all: (statement, ...args) => query(statement,args).toArray(),
    run: (statement, ...args) => { const cursor=query(statement,args); cursor.toArray(); return cursor.rowsWritten; },
    tx: fn => storage.transactionSync(fn),
  };
}

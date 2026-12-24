/**
 * AlienDB Mobile Web ESM SDK TypeScript declarations.
 * Every 64-bit integer (Alien signed 61-bit i64 / unsigned 60-bit u60) uses `bigint`.
 */

export type DbErrorCode =
  | 'bad-argument'
  | 'schema-error'
  | 'not-found'
  | 'exists'
  | 'locked'
  | 'database-corrupt'
  | 'persist-failed'
  | 'persist-backlog'
  | 'durability-unavailable'
  | 'durability-degraded'
  | 'capacity-exceeded'
  | 'storage-full'
  | 'maintenance-required'
  | 'invalid-state'
  | 'limit-exceeded'
  | 'internal-error'
  | 'unknown-outcome'
  | 'unsupported-platform'
  | 'unsupported-profile'
  | 'handle-poisoned'
  | 'duplicate-key'
  | 'index-unavailable'
  | 'schema-too-new'
  | 'schema-older'
  | 'read-only'
  | 'protocol-error'
  | 'wrong-key'
  | 'auth-failed'
  | 'busy'
  | 'aborted';

export class AlienDBError extends Error {
  readonly code: DbErrorCode;
  readonly status: number;
  readonly details?: Record<string, unknown>;

  constructor(
    code: DbErrorCode,
    message: string,
    status?: number,
    details?: Record<string, unknown>,
  );
}

export declare const ADMP_WASM_TOTAL_CAP: number;
export declare const DUR_MODE_NONE: number;
export declare const DUR_MODE_NORMAL: number;
export declare const DUR_MODE_FULL: number;
export declare const DUR_CLASS_NONE: number;
export declare const DUR_CLASS_TERM: number;
export declare const DUR_CLASS_POWER: number;
export declare const PROFILE_LOCAL: number;
export declare const PROFILE_CORE: number;
export declare const PROFILE_SEARCH: number;
export declare const PROFILE_FULL: number;
export declare const I61_MIN: bigint;
export declare const I61_MAX: bigint;
export declare const U60_MAX: bigint;
export declare const OP: Readonly<Record<string, number>>;
export declare const STATUS: Readonly<Record<string, number>>;
export declare function assertI61(v: bigint | number, name?: string): bigint;
export declare function assertU60(v: bigint | number, name?: string): bigint;

export type DurabilityModeName = 'none' | 'normal' | 'full';
export type DurabilityClassName = 'none' | 'termination-safe' | 'power-safe';
export type ProfileName = 'local' | 'core' | 'search' | 'full';
export type ColumnTypeName = 'i64' | 'f64' | 'bool' | 'str' | 'bytes';
export type SyncGranularityName = 'local' | 'cell' | 'row';

export type MvValue =
  | null
  | boolean
  | bigint
  | number
  | string
  | Uint8Array
  | MvValue[];

export type DbScalar = null | boolean | bigint | number | string | Uint8Array;

export interface DbRow {
  pk: bigint;
  values: DbScalar[];
}

export interface ColumnSchema {
  id: bigint;
  name: string;
  type: ColumnTypeName;
  nullable?: boolean;
  maxBytes?: bigint;
  min?: bigint;
  max?: bigint;
}

export interface TableSchema {
  id: bigint;
  name: string;
  version: bigint;
  pkColumn: string;
  syncGranularity?: SyncGranularityName;
  extraLocalStructs?: bigint;
  columns: ColumnSchema[];
}

export interface StructSpec {
  id: bigint;
  defVersion: bigint;
  kind: bigint;
  available?: boolean;
}

export interface PlatformSupportOptions {
  allowInsecureTestHost?: boolean;
}

export interface SealConfig {
  dbId: Uint8Array;
  dekAtRest: Uint8Array;
  groupId?: bigint;
  dekSync?: Uint8Array | null;
  minGeneration?: bigint;
}

export interface CreateOptions {
  name: string;
  tables: TableSchema[];
  schemaVersion?: bigint;
  durabilityMode?: DurabilityModeName;
  heapBudget?: bigint;
  gcHeadroom?: bigint;
  replicaId?: bigint;
  structs?: StructSpec[];
  profile?: ProfileName;
  wasmUrl?: string | URL;
  wasmBytes?: Uint8Array;
  codecWasmUrl?: string | URL;
  codecWasmBytes?: Uint8Array | WebAssembly.Module;
  seal?: SealConfig;
  sealWasmUrl?: string | URL;
  sealWasmBytes?: Uint8Array;
  workerUrl?: string | URL;
  dedicatedWorker?: boolean;
  allowInsecureTestHost?: boolean;
  port?: MessagePort;
  env?: Record<string, unknown>;
  host?: unknown;
}

export interface OpenOptions {
  name: string;
  expectedSchemaVersion?: bigint;
  requireWritable?: boolean;
  gcHeadroom?: bigint;
  profile?: ProfileName;
  wasmUrl?: string | URL;
  wasmBytes?: Uint8Array;
  codecWasmUrl?: string | URL;
  codecWasmBytes?: Uint8Array | WebAssembly.Module;
  seal?: SealConfig;
  sealWasmUrl?: string | URL;
  sealWasmBytes?: Uint8Array;
  openVerify?: 'full' | 'lazy-block';
  segFormat?: 1 | 2;
  /** Optional pre-replay SearchDef definitions delivered via OP-OPEN-DEFS before replay (Design section 6.2). */
  searchDefs?: Array<{
    tableId: bigint | number;
    defVersion: bigint | number;
    fields: Array<[bigint | number, number]>;
    hasRank?: boolean;
    rankCol?: bigint | number;
    rankDesc?: boolean;
  }>;
  workerUrl?: string | URL;
  dedicatedWorker?: boolean;
  allowInsecureTestHost?: boolean;
  port?: MessagePort;
  env?: Record<string, unknown>;
  host?: unknown;
}

export interface DestroyOptions {
  codecWasmUrl?: string | URL;
  codecWasmBytes?: Uint8Array | WebAssembly.Module;
  workerUrl?: string | URL;
  dedicatedWorker?: boolean;
  allowInsecureTestHost?: boolean;
  port?: MessagePort;
  env?: Record<string, unknown>;
  host?: unknown;
}

export type WriteOp =
  | { kind: 'insert'; tableId: bigint; row: DbRow }
  | { kind: 'upsert'; tableId: bigint; row: DbRow }
  | { kind: 'update'; tableId: bigint; pk: bigint; patches: Array<[bigint, DbScalar]> }
  | { kind: 'delete'; tableId: bigint; pk: bigint };

export interface WriteOptions {
  physicalTimeMs?: bigint;
  flush?: boolean;
}

export interface WriteResult {
  lsn: bigint;
  publishedLsn: bigint;
  durableFrontier: bigint;
  dirtySubscriptionIds: bigint[];
}

export type AccessPath =
  | { kind: 'pk'; pk: bigint }
  | { kind: 'pk-range'; lo: bigint; hi: bigint }
  | { kind: 'scan' };

export interface SortKey {
  col: bigint;
  desc?: boolean;
  nullsLast?: boolean;
}

export type PageSpec =
  | { kind: 'all'; limit: bigint }
  | { kind: 'pk-cursor'; hasAfter: boolean; afterPk: bigint; limit: bigint }
  | { kind: 'offset'; handleId: bigint; lsn: bigint; offset: bigint; limit: bigint };

export interface QueryBudget {
  maxWork: bigint;
  maxHeap: bigint;
  maxRows: bigint;
}

export interface QuerySpec {
  tableId: bigint;
  access?: AccessPath;
  predicate?: MvValue;
  sorts?: SortKey[];
  page?: PageSpec;
  projection?: bigint[] | null;
  budget?: QueryBudget | null;
  aggMode?: bigint;
  aggOps?: MvValue[];
  groupCol?: bigint;
}

export interface QueryResult {
  handleId: bigint;
  lsn: bigint;
  rows: DbRow[];
  hasMore: boolean;
  nextPk: bigint;
  workCharged: bigint;
  heapCharged: bigint;
  rawBody: MvValue[];
}

export interface SearchRequest {
  tableId: bigint;
  query: string;
  k: bigint;
  allPrefix?: boolean;
  unrankedOnly?: boolean;
}

export interface SearchHit {
  pk: bigint;
  score: number;
}

export interface SearchResult {
  handleId: bigint;
  lsn: bigint;
  hits: SearchHit[];
  pks?: bigint[];
  cacheHit: boolean;
  indexGen: bigint;
}

export interface VectorSearchRequest {
  structId: bigint;
  vector: number[];
  k: bigint;
  efSearch?: bigint;
  exact?: boolean;
  allowedPks?: bigint[] | null;
  bm25Pks?: bigint[] | null;
  rrfK?: number;
}

export interface VectorHit {
  pk: bigint;
  score: number;
}

export interface SubscribeSpec {
  targetTableIds: bigint[];
  targetStructIds?: bigint[];
  query: QuerySpec;
}

export type SubscribeEvent =
  | { type: 'initial'; subscriptionId: bigint; lsn: bigint; result: QueryResult }
  | { type: 'update'; subscriptionId: bigint; lsn: bigint; result: QueryResult }
  | { type: 'durability-lost'; logName: string; fromLsn: bigint; toLsn: bigint }
  | { type: 'closed'; reason: 'unsubscribed' | 'closed' | 'trapped' };

export interface DbStats {
  phase: bigint;
  profile: bigint;
  durMode: bigint;
  durClass: bigint;
  readOnly: boolean;
  poisoned: boolean;
  publishedLsn: bigint;
  durableFrontier: bigint;
  cutLsn: bigint;
  nextLsn: bigint;
  manifestGen: bigint;
  activeLogSeq: bigint;
  liveBytes: bigint;
  dirtySubscriptions: bigint;
}

export interface PollResult {
  dirtyIds: bigint[];
  poisoned: boolean;
  readOnly: boolean;
  rebuildFencePending: boolean;
}

export interface CheckpointResult {
  checkpointId: bigint;
  manifestGen: bigint;
  manifestGeneration: bigint;
  segmentName: string;
  registerSegmentName: string | null;
  obsoleteFiles: string[];
}

export interface SyncBindResult {
  groupId: bigint;
  lsn: bigint;
  flushBeforePublish: boolean;
}

export interface SyncPassResult {
  kind: bigint;
  wire: Uint8Array | null;
  clockSkew: boolean;
  stageLsn: bigint;
}

export interface SyncStepRequest {
  role: bigint;
  peerId: string;
  wire: Uint8Array;
  physicalTimeMs?: bigint;
  maxRespRows?: bigint;
  sealed?: boolean;
  inDirection?: 1 | 2;
  outDirection?: 1 | 2;
}

export type SyncStepResult =
  | { role: 0n; responseWire: Uint8Array | null; changed: boolean; clockSkew: boolean; stageLsn: bigint }
  | { role: 1n; kind: bigint; wire: Uint8Array | null; clockSkew: boolean; stageLsn: bigint };

export interface SyncAbortResult {
  remainingPasses: bigint;
}

export interface PlatformSupportResult {
  supported: boolean;
  missing: string[];
  details: {
    secureContext: boolean;
    wasmTailCalls: boolean;
    opfs: boolean;
    webLocks: boolean;
    worker: boolean;
  };
}

export function initWebCodec(wasmSource: WebAssembly.Module | Uint8Array | ArrayBuffer | null): boolean;
export function hasWebCodec(): boolean;
export function checkPlatformSupport(
  env?: Record<string, unknown>,
  options?: PlatformSupportOptions,
): PlatformSupportResult;
export function disposeSharedWorker(): void;

export class AlienDBMobile {
  readonly dbId: string;
  readonly name: string;
  readonly profile: ProfileName;
  readonly readOnly: boolean;
  readonly durabilityDegraded: boolean;
  readonly persisted: boolean;
  readonly manifestGeneration: bigint;
  readonly closed: boolean;

  static checkPlatformSupport(
    env?: Record<string, unknown>,
    options?: PlatformSupportOptions,
  ): PlatformSupportResult;
  static disposeSharedWorker(): void;
  static create(
    options: CreateOptions,
  ): Promise<{ created: true; editionId: string; manifestGeneration: bigint; persisted: boolean }>;
  static open(options: OpenOptions): Promise<AlienDBMobile>;
  static destroy(name: string, options?: DestroyOptions): Promise<void>;

  newId(): Promise<bigint>;
  write(ops: WriteOp[], options?: WriteOptions): Promise<WriteResult>;
  flush(): Promise<{ flushedLsn: bigint }>;
  get(tableId: bigint, pk: bigint): Promise<DbRow | null>;
  query(spec: QuerySpec): Promise<QueryResult>;
  search(req: SearchRequest): Promise<SearchResult>;
  vectorSearch(req: VectorSearchRequest): Promise<VectorHit[]>;
  maintain(args: MvValue[]): Promise<MvValue>;
  setSegFormat(segFormat: 1 | 2): Promise<{ segFormat: 1 | 2 }>;
  maintainCheckpoint(options?: { signal?: AbortSignal }): Promise<CheckpointResult>;
  syncCreateGroup(groupId: bigint): Promise<SyncBindResult>;
  syncJoin(groupId: bigint): Promise<SyncBindResult>;
  syncPass(peerId: string, passId: bigint, budgetRoundTrips?: bigint): Promise<SyncPassResult>;
  syncStep(req: SyncStepRequest): Promise<SyncStepResult>;
  syncAbort(peerId: string): Promise<SyncAbortResult>;
  syncSeal(direction: 1 | 2, rawAdmc: Uint8Array): Promise<Uint8Array>;
  syncOpen(expectedDir: 1 | 2, sealedEnv: Uint8Array): Promise<Uint8Array>;
  stats(): Promise<DbStats>;
  poll(): Promise<PollResult>;
  subscribe(spec: SubscribeSpec): AsyncIterable<SubscribeEvent>;
  close(): Promise<void>;
}

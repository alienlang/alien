/** AlienDB Mobile Web: i64 and u60 use `bigint`. */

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

export type DbScalar = null | boolean | bigint | number | string | Uint8Array;
/** Required bigint/flag groups, plus optional groups (any type or bigint), per shape. */
type Ints<K extends string> = Record<K, bigint>;
type Flags<K extends string> = Record<K, boolean>;
type Opt<K extends string, T> = Partial<Record<K, T>>;
type OptInts<K extends string> = Opt<K, bigint>;
export type MvValue = DbScalar | MvValue[];

export interface DbRow {
  pk: bigint;
  values: DbScalar[];
}

export interface ColumnSchema extends OptInts<'maxBytes' | 'min' | 'max'> {
  id: bigint;
  name: string;
  type: ColumnTypeName;
  nullable?: boolean;
}

export interface TableSchema extends Ints<'id' | 'version'> {
  name: string;
  pkColumn: string;
  syncGranularity?: SyncGranularityName;
  extraLocalStructs?: bigint;
  columns: ColumnSchema[];
}

export interface StructSpec extends Ints<'id' | 'defVersion' | 'kind'> {
  available?: boolean;
}

export interface PlatformSupportOptions {
  allowInsecureTestHost?: boolean;
}

export interface SealConfig extends OptInts<'groupId' | 'minGeneration'> {
  dbId: Uint8Array;
  dekAtRest: Uint8Array;
  dekSync?: Uint8Array | null;
}

/** Codec and Worker transport choices shared by every lifecycle call. */
interface TransportOptions
  extends PlatformSupportOptions, Opt<'codecWasmUrl' | 'workerUrl', string | URL> {
  codecWasmBytes?: Uint8Array | WebAssembly.Module;
  dedicatedWorker?: boolean;
  port?: MessagePort;
  env?: Record<string, unknown>;
  host?: unknown;
}

/** Named-database choices shared by create and open. */
interface DatabaseOptions
  extends TransportOptions, Opt<'wasmUrl' | 'sealWasmUrl', string | URL>,
    Opt<'wasmBytes' | 'sealWasmBytes', Uint8Array> {
  name: string;
  gcHeadroom?: bigint;
  profile?: ProfileName;
  seal?: SealConfig;
}

export interface CreateOptions
  extends DatabaseOptions, OptInts<'schemaVersion' | 'heapBudget' | 'replicaId'> {
  tables: TableSchema[];
  durabilityMode?: DurabilityModeName;
  structs?: StructSpec[];
}

export interface OpenOptions extends DatabaseOptions {
  expectedSchemaVersion?: bigint;
  requireWritable?: boolean;
  openVerify?: 'full' | 'lazy-block' | 'rescue';
  segFormat?: 1 | 2;
  /** Search definitions sent before replay via OP-OPEN-DEFS. */
  searchDefs?: Array<{
    tableId: bigint | number;
    defVersion: bigint | number;
    fields: Array<[bigint | number, number]>;
    hasRank?: boolean;
    rankCol?: bigint | number;
    rankDesc?: boolean;
  }>;
}

export interface DestroyOptions extends TransportOptions {}

export type WriteOp =
  | { kind: 'insert'; tableId: bigint; row: DbRow }
  | { kind: 'upsert'; tableId: bigint; row: DbRow }
  | { kind: 'update'; tableId: bigint; pk: bigint; patches: Array<[bigint, DbScalar]> }
  | { kind: 'delete'; tableId: bigint; pk: bigint };

export interface WriteOptions {
  physicalTimeMs?: bigint;
  flush?: boolean;
}

export interface WriteResult extends Ints<'lsn' | 'publishedLsn' | 'durableFrontier'> {
  dirtySubscriptionIds: bigint[];
}

export type AccessPath =
  | { kind: 'pk'; pk: bigint }
  | { kind: 'pk-range'; lo: bigint; hi: bigint }
  | { kind: 'scan' };

export interface SortKey extends Opt<'desc' | 'nullsLast', boolean> {
  col: bigint;
}

export type PageSpec =
  | { kind: 'all'; limit: bigint }
  | { kind: 'pk-cursor'; hasAfter: boolean; afterPk: bigint; limit: bigint }
  | { kind: 'offset'; handleId: bigint; lsn: bigint; offset: bigint; limit: bigint };

export interface QueryBudget extends Ints<'maxWork' | 'maxHeap' | 'maxRows'> {}

export interface QuerySpec extends OptInts<'aggMode' | 'groupCol'> {
  tableId: bigint;
  access?: AccessPath;
  predicate?: MvValue;
  sorts?: SortKey[];
  page?: PageSpec;
  projection?: bigint[] | null;
  budget?: QueryBudget | null;
  aggOps?: MvValue[];
}

export interface QueryResult
  extends Ints<'handleId' | 'lsn' | 'nextPk' | 'workCharged' | 'heapCharged'> {
  rows: DbRow[];
  hasMore: boolean;
  rawBody: MvValue[];
}

export interface SearchRequest extends Ints<'tableId' | 'k'>, Opt<'allPrefix' | 'unrankedOnly', boolean> {
  query: string;
}

interface RankedHit {
  pk: bigint;
  score: number;
}

export interface SearchHit extends RankedHit {}

export interface SearchResult extends Ints<'handleId' | 'lsn' | 'indexGen'> {
  hits: SearchHit[];
  pks?: bigint[];
  cacheHit: boolean;
}

export interface VectorSearchRequest
  extends Ints<'structId' | 'k'>, Opt<'allowedPks' | 'bm25Pks', bigint[] | null> {
  vector: number[];
  efSearch?: bigint;
  exact?: boolean;
  rrfK?: number;
}

export interface VectorHit extends RankedHit {}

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

export interface DbStats
  extends Ints<
    | 'phase' | 'profile' | 'durMode' | 'durClass' | 'publishedLsn' | 'durableFrontier'
    | 'cutLsn' | 'nextLsn' | 'manifestGen' | 'activeLogSeq' | 'liveBytes' | 'dirtySubscriptions'
  >, Flags<'readOnly' | 'poisoned'> {}

export interface PollResult extends Flags<'poisoned' | 'readOnly' | 'rebuildFencePending'> {
  dirtyIds: bigint[];
}

export interface CheckpointResult
  extends Ints<'checkpointId' | 'manifestGen' | 'manifestGeneration'> {
  segmentName: string;
  registerSegmentName: string | null;
  obsoleteFiles: string[];
}

export interface SyncBindResult extends Ints<'groupId' | 'lsn'> {
  flushBeforePublish: boolean;
}

export interface SyncPassResult extends Ints<'kind' | 'stageLsn'> {
  wire: Uint8Array | null;
  clockSkew: boolean;
}

export interface SyncStepRequest
  extends OptInts<'physicalTimeMs' | 'maxRespRows'>, Opt<'inDirection' | 'outDirection', 1 | 2> {
  role: bigint;
  peerId: string;
  wire: Uint8Array;
  sealed?: boolean;
}

export type SyncStepResult =
  | { role: 0n; responseWire: Uint8Array | null; changed: boolean; clockSkew: boolean; stageLsn: bigint }
  | ({ role: 1n } & SyncPassResult);

export interface SyncAbortResult {
  remainingPasses: bigint;
}

export interface PlatformSupportResult {
  supported: boolean;
  missing: string[];
  details: Flags<'secureContext' | 'wasmTailCalls' | 'opfs' | 'webLocks' | 'worker'>;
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

  static checkPlatformSupport(env?: Record<string, unknown>,
    options?: PlatformSupportOptions): PlatformSupportResult;
  static disposeSharedWorker(): void;
  static create(
    options: CreateOptions,
  ): Promise<{ created: true; editionId: string; manifestGeneration: bigint; persisted: boolean }>;
  static open(options: OpenOptions): Promise<AlienDBMobile>;
  static destroy(name: string, options?: DestroyOptions): Promise<void>;

  newId(): Promise<bigint>;
  /** Ordered and atomic. Deleting a missing key rejects the batch with 'not-found' (912). */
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
export {};

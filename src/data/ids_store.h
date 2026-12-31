/* ids_store.h — IDIconStudio 2.3 Data 层：SQLite 仓储（企业级存储地基）
 *
 * 设计参考（借设计不抄代码，见 docs/audit/github-architecture-selection.md）：
 *  - FMDB 的 DatabaseQueue：单连接 + 串行锁，所有读写排队，杜绝并发写坏库
 *  - WCDB 的迁移/修复思路：schema 版本表 + 迁移前备份 + 打开时完整性检查
 *  - MMKV 的 KV 接口形态：settings/小状态走 kv 表 get/set
 *
 * 约定：
 *  - 内部存储一律进 SQLite（WAL+事务），JSON/TSV 只作导入导出交换格式
 *  - cookies/密钥不进库，只走 Keychain
 *  - 所有函数线程安全；回调在调用线程执行，内部锁为递归锁，
 *    回调内可重入调用本模块接口（如 selection_list 回调内 selection_load）；
 *    但迭代中修改正在遍历的同一张表可能跳行/漏行，删改同表请先在回调里
 *    收集 key、遍历结束后再执行
 *  - 返回 0 成功，非 0 失败，ids_store_last_error() 取原因
 *    (删除类返回删除行数、get 类返回实际长度,见各函数注;例外不套此口径)
 *  - 事务归属开启线程:他人事务期间其它线程 API 等待其结束;
 *    非归属线程 commit/rollback 返回 -2 且不影响该事务
 */
#ifndef IDS_STORE_H
#define IDS_STORE_H

typedef struct IDSStore IDSStore;

/* 打开（不存在则建库并迁移到最新 schema）。path 为 .sqlite 文件全路径。
   失败时若已分配句柄,*out 仍交出该句柄供 ids_store_last_error() 读原因,
   调用方必须 ids_store_close() 它;参数/内存失败时 *out=NULL。 */
int  ids_store_open(const char *path, IDSStore **out);
void ids_store_close(IDSStore *s);
const char *ids_store_last_error(IDSStore *s);
int  ids_store_schema_version(IDSStore *s);
/* WAL checkpoint(PASSIVE) + 增量 vacuum，App 进后台时调用。 */
int  ids_store_checkpoint(IDSStore *s);

/* ---- 事务（批量写入必须包事务，一次提交；归属线程嵌套计数，
   非归属 commit/rollback 返回 -2，无事务时二者为无操作成功） ---- */
int ids_store_begin(IDSStore *s);
int ids_store_commit(IDSStore *s);
int ids_store_rollback(IDSStore *s);

/* ---- KV（settings/小状态，ns 分命名空间） ---- */
int ids_kv_set(IDSStore *s, const char *ns, const char *key,
               const void *val, unsigned long len);
/* 返回实际长度，-1 不存在/失败；buf 可为 NULL 只查长度。
   cap 小于实际长度时只拷 cap 字节、返回值仍为实际长度(调用方据此判截断)。 */
long ids_kv_get(IDSStore *s, const char *ns, const char *key,
                void *buf, unsigned long cap);
int ids_kv_delete(IDSStore *s, const char *ns, const char *key);

/* ---- ID 库（替代 bundleid清单.txt 内部存储，导出仍生成 txt） ---- */
typedef struct {
    const char *bundle_id;   /* 主键之一，原样存但比较不敏感大小写
                                (schema v3 COLLATE NOCASE，与旧 strEqNoCase 同口径) */
    const char *region;      /* 区服，如 CN/US，空串=未标注 */
    const char *input_name;  /* 用户输入名 */
    const char *store_name;  /* 商店 App 名 */
    const char *developer;
    const char *version;
    double      score;       /* 匹配度 0..1，-1 未知 */
    const char *source;      /* 来源标记 */
} IDSIdEntry;
/* upsert：同 (bundle_id,region)(bid 不敏感大小写)更新字段并刷新 updated；
   空字符串字段与 score<0 不覆盖已有值(稀疏行不清空富字段)。 */
int  ids_id_upsert(IDSStore *s, const IDSIdEntry *e);
/* 返回删除行数(0=无此 bid+区服)，-1 失败。region=NULL 按空区服。 */
int  ids_id_delete(IDSStore *s, const char *bundle_id, const char *region);
/* P2:按 bid 删全部区服,返回删除行数(-1失败);exists_bid 不分区服 */
int  ids_id_delete_bid(IDSStore *s, const char *bundle_id);
int  ids_id_exists(IDSStore *s, const char *bundle_id, const char *region);
int  ids_id_exists_bid(IDSStore *s, const char *bundle_id);
int  ids_id_clear(IDSStore *s);
long ids_id_count(IDSStore *s);
/* 按 Bundle ID 去重计数(同 ID 多区服只计一,对外计数口径) */
long ids_id_unique_count(IDSStore *s);
typedef int (*IDSIdRowFn)(void *ctx, const IDSIdEntry *row,
                          long long created, long long updated);
/* 按 rowid(插入序)遍历；fn 返回非 0 提前停止。 */
int  ids_id_list(IDSStore *s, IDSIdRowFn fn, void *ctx);

/* ---- 保存清单（替代 saved-id-selections/index.tsv + 每清单文件） ---- */
int  ids_selection_save(IDSStore *s, const char *name,
                        const IDSIdEntry *items, long n);
typedef int (*IDSSelFn)(void *ctx, const char *name, long count,
                        long long updated);
int  ids_selection_list(IDSStore *s, IDSSelFn fn, void *ctx);
int  ids_selection_load(IDSStore *s, const char *name,
                        IDSIdRowFn fn, void *ctx);
int  ids_selection_delete(IDSStore *s, const char *name);
/* 失效扫描换 ID:保存清单内旧 bid 同步换新 bid+区服(同清单已有新条目则去重删旧) */
int  ids_selection_replace_bid(IDSStore *s, const char *old_bid,
                               const char *new_bid, const char *orig_region,
                               const char *region);
int  ids_selection_clear_all(IDSStore *s);

/* ---- 图标绑定（替代 绑定映射.txt） ---- */
int ids_binding_set(IDSStore *s, const char *pack, const char *bundle_id,
                    const char *icon_file);
typedef int (*IDSBindFn)(void *ctx, const char *bundle_id,
                         const char *icon_file);
int ids_binding_list(IDSStore *s, const char *pack, IDSBindFn fn, void *ctx);
int ids_binding_clear_pack(IDSStore *s, const char *pack);
/* P2:一 bid 可多图(v2 主键含 icon_file);icon_file=NULL 删该 bid 全部 */
int ids_binding_delete(IDSStore *s, const char *pack, const char *bundle_id,
                       const char *icon_file);
int ids_binding_delete_icon(IDSStore *s, const char *pack, const char *icon_file);
/* 换 ID:全部图标包绑定 old->new 一并迁移(冲突行去重) */
int ids_binding_replace_bid(IDSStore *s, const char *old_bid, const char *new_bid);

/* ---- Muse 页缓存（替代 muse-chat-cache.json / 每对话缓存文件） ---- */
/* payload 为不透明字节（上层序列化），本层不解析 JSON。 */
int  ids_chat_cache_set(IDSStore *s, const char *conv_key,
                        const void *payload, unsigned long len);
long ids_chat_cache_get(IDSStore *s, const char *conv_key,
                        void *buf, unsigned long cap);
int  ids_chat_cache_clear(IDSStore *s, const char *conv_key); /* NULL=全清 */
typedef int (*IDSChatKeyFn)(void *ctx, const char *conv_key, long len);
int  ids_chat_cache_list(IDSStore *s, IDSChatKeyFn fn, void *ctx);

/* ---- 对话自定义名（替代 muse-conv-names.json） ---- */
int ids_conv_name_set(IDSStore *s, const char *key, const char *name);
/* 0 成功，1 成功但已按 UTF-8 边界截断，-1 不存在/失败。 */
int ids_conv_name_get(IDSStore *s, const char *key, char *buf, unsigned long cap);
int ids_conv_name_delete(IDSStore *s, const char *key);
int ids_conv_name_clear_all(IDSStore *s);
typedef int (*IDSConvNameFn)(void *ctx, const char *key, const char *name);
int ids_conv_name_list(IDSStore *s, IDSConvNameFn fn, void *ctx);

/* ---- 隐藏集（替代 muse-hidden.json） ---- */
int ids_hidden_add(IDSStore *s, const char *conv_key, const char *msg_hash);
int ids_hidden_contains(IDSStore *s, const char *conv_key, const char *msg_hash);
int ids_hidden_clear(IDSStore *s, const char *conv_key); /* NULL=全清 */
/* P2:按 msg_hash 批量清(隐藏对话标题集用 hash='' 一类);list 全量遍历 */
int ids_hidden_clear_hash(IDSStore *s, const char *msg_hash);
typedef int (*IDSHiddenFn)(void *ctx, const char *conv_key, const char *msg_hash);
int ids_hidden_list(IDSStore *s, IDSHiddenFn fn, void *ctx);

/* ---- 旧数据迁移标记（防重复导入） ---- */
int ids_migration_done(IDSStore *s, const char *name);
int ids_migration_mark(IDSStore *s, const char *name, long rows);

#endif

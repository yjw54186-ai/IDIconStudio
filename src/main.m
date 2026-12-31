/* IDIconStudio 2.5 unity build: module order is load-bearing.
   Split from the 37368-line single file in P1; concatenation of
   the module files in this order was verified byte-identical
   to the pre-split main.m (docs/audit/p1-split-verification.txt). */
#include "modules/01-core-runtime.inc.m"
#include "modules/01b-theme.inc.m"   /* 深色主题:动态语义色+三选持久化 theme.dark */
#include "modules/02-container-log-zip-lan.inc.m"
#include "modules/03-diagnostics-bundleid.inc.m"
#include "modules/03b-store-glue.inc.m"
#include "modules/04-search-engine.inc.m"
#include "modules/05-pending-query.inc.m"
#include "modules/06-idstore-inflate.inc.m"
#include "modules/07-iconpack-manifest.inc.m"
#include "modules/08-index-binding.inc.m"
#include "modules/09-iconpage-fetch.inc.m"
#include "modules/10-home-data-glass.inc.m"
#include "modules/11-home-list-grid.inc.m"
#include "modules/12-iconlist-export.inc.m"
#include "modules/13-binding-pickers.inc.m"
#include "modules/14-modals-export.inc.m"
#include "modules/15-packs-names.inc.m"
#include "modules/16-visual-motion.inc.m"
#include "modules/17-splash-root.inc.m"
#include "modules/18-shell-discover.inc.m"
#include "modules/19-networkhub.inc.m"   /* 2.7 Network Hub 占位,真隧道云编译 */
#include "modules/20-discover-mine.inc.m"
#include "modules/20b-seed-data.inc.m"   /* P4:编译期种子数组 */
#include "modules/20c-company-artists.inc.m"   /* 公司系开发商 artistId(官方接口生成) */
#include "modules/21-scan-data.inc.m"
#include "modules/22-scan-ui-saved.inc.m"
#include "modules/22b-query-layout.inc.m"   /* 2.5.beta1:2.4查询页框架合并(容器/大卡/圆环/菜单/详情抽屉) */
#include "modules/23-scan-render-actions.inc.m"
#include "modules/24-muse-state-dialog.inc.m"
#include "modules/26-muse-avatar-cookies.inc.m"
#include "modules/32-muse-layout-voice.inc.m"
#include "modules/34-muse-render-build.inc.m"
#include "modules/35-muse-conv-attach.inc.m"
static int stxDebounce(long,int); static void stxOnScanWillStart(int);
static void stxOnScanProgress(void); static void stxOnScanFinished(void);
static void stxOnScanCancelled(void); static void stxOnScanFailed(void);
static int stxGridMatch(int); static const char *stxEmptyText(void);
static const char *stxBadgeText(int); static id_t stxBadgeColor(int);
static const char *stxRowFullLabel(int); static void stxRefreshIfOpen(void);
static int stxHandleTag(long); static void stxAutoScanCheckOnLaunch(void);
static void stxImportPickedURL(id_t); static void stxOnLayoutChange(void);
static const char *stxModeHintText(void);
static int stxAllSkip(void); static const char *stxAllSkipText(void);
static const char *stxGridQuerySuffix(void);
static int stxOptDesens(void);
static void stxMaskBid(const char *, char *, size_t);
static void stxMaskName(const char *, char *, size_t);
static void stxShareGuard(const char *, void (^)(void));
#include "modules/35b-stale-scan.inc.m"   /* 失效扫描(新框架) */
#include "modules/35d-stale-extras.inc.m"   /* 失效扫描体验批:更多与设置/名单/历史/定时 */
#include "modules/35e-menu-extras.inc.m"   /* 菜单扩展:切换AI助手/每日推荐/下载管理/快捷短语 */
#include "modules/36-muse-log-pages.inc.m"
#include "modules/36b-chat-core.inc.m"   /* 移植C:新核心接线(DualAIChat) */
#include "modules/37-app-main.inc.m"
#include "modules/38-webui-shell.inc.m"   /* 2.7 WebUI 浏览器界面+最小原生壳(constructor 自启动,不改37) */

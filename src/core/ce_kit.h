/* ce.kit 内置控件/动画框架(17:50用户定内置框架提升稳定性性能过渡):
   纯C零依赖,编进主二进制,不引外部开源库源码(本机无SDK头文件/libc++,
   QMUI/Lottie/SDWebImage等ObjC/Swift/C++库编不过,选型评估见
   docs/review-framework-embed-2.5.md)。弹簧/粒子预算/布局令牌
   参数收口一处,宿主机可测,过渡动画参数全App同源。 */
#ifndef CE_KIT_H
#define CE_KIT_H
/* framework.big CEKit静态大框架 v2:主题/动画/手势/粒子/布局令牌单源,
   静态libCEKit.a编入主二进制,零dyld/零嵌套签名风险(评审NO-GO动态框架) */
#define CE_KIT_VERSION "2.0.0"
#ifdef __cplusplus
extern "C" {
#endif
const char *ce_kit_version(void);
double ce_kit_motion_duration(int kind); /*0按压1弹窗2切页*/
double ce_kit_ease_out(double t);
int ce_kit_layout_columns(double width,double cell,double gap);
int ce_kit_particle_budget(int buttons,int reduceMotion,int lowPower);
double ce_kit_gesture_threshold(int kind); /*0长按秒1拖起pt*/
double ce_kit_clamp(double v, double lo, double hi);
/* 临界阻尼弹簧步进:返回新位置,vel原地更新;dt秒,stiffness/damping */
double ce_kit_spring(double pos, double target, double *vel, double dt,
                     double stiffness, double damping);
#ifdef __cplusplus
}
#endif
#endif

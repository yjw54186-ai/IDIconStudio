#include "ce_kit.h"
/* 本机SDK无math.h头文件,手写声明(libm随系统链接) */
static int ce_finite(double v) { return v == v && v < 1e308 && v > -1e308; }
double ce_kit_clamp(double v, double lo, double hi) {
    if (!ce_finite(lo)) lo = 0;
    if (!ce_finite(hi) || hi < lo) return lo;
    if (!ce_finite(v)) return lo;
    return v < lo ? lo : (v > hi ? hi : v);
}
double ce_kit_spring(double pos, double target, double *vel, double dt,
                     double stiffness, double damping) {
    if (!vel || !ce_finite(pos) || !ce_finite(target) ||
        !ce_finite(*vel) || !ce_finite(dt) || dt <= 0) return pos;
    if (!ce_finite(stiffness) || stiffness < 0) stiffness = 0;
    if (!ce_finite(damping) || damping < 0) damping = 0;
    if (dt > 1.0 / 30.0) dt = 1.0 / 30.0;   /* 大帧钳制防弹簧爆炸 */
    double a = stiffness * (target - pos) - damping * (*vel);
    *vel += a * dt;
    if (!ce_finite(*vel)) { *vel = 0; return target; }
    double np = pos + (*vel) * dt;
    return ce_finite(np) ? np : target;
}
const char *ce_kit_version(void){return CE_KIT_VERSION;}
double ce_kit_motion_duration(int k){static const double d[]={0.18,0.32,0.38,1.20,0.50};return (k>=0&&k<5)?d[k]:0.32;}
double ce_kit_ease_out(double t){t=ce_kit_clamp(t,0,1);double u=1-t;return 1-u*u*u;}
int ce_kit_layout_columns(double w,double cell,double gap){if(!(cell>0)||!(w>0))return 1;if(!(gap>=0))gap=0;double q=(w+gap)/(cell+gap);if(!(q>=1))return 1;if(q>8)return 8;return (int)q;}
int ce_kit_particle_budget(int n,int rm,int lp){if(rm||n<=0)return 0;if(n>288)n=288;int per=n<=6?48:(n<=12?36:(n<=18?24:16));int t=n*per;if(lp)t/=2;return t>288?288:t;}
double ce_kit_gesture_threshold(int k){return k==0?0.45:(k==1?8.0:0.50);}

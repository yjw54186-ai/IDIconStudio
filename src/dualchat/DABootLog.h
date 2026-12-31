#import <Foundation/Foundation.h>
/* Staged-boot evidence: every launch stage appends one line to
   Documents/boot-log.txt synchronously, so a launch crash leaves the
   last completed stage on disk (visible in Files via file sharing,
   and in-app via the shell log button). */
void DABootLogC(const char *stage);    /* pure-C stage line, safe before any ObjC class use */
void DABootLogInstall(void);          /* exception handler + session header */
void DABootLog(NSString *stage);      /* append one stage line */
NSString *DABootLogPath(void);
NSString *DABootLogContents(void);

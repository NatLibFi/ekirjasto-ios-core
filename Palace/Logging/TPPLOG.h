#ifndef Simplified_TPPLOG_h
#define Simplified_TPPLOG_h

// Use debug logging by default so normal Objective-C diagnostics do not reach Crashlytics.
#define TPPLOG(s) \
  [Log debugMessage:s \
    file:[NSString stringWithCString:__FILE__ encoding:NSUTF8StringEncoding] \
    line:__LINE__ \
    function:[NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding]];

#define TPPLOG_F(s, ...) \
  [Log debugMessage:[NSString stringWithFormat:s, __VA_ARGS__] \
    file:[NSString stringWithCString:__FILE__ encoding:NSUTF8StringEncoding] \
    line:__LINE__ \
    function:[NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding]];

// Use these macros for Objective-C conditions that should remain visible in production diagnostics.
#define TPPLOG_WARN(s) \
  [Log warnMessage:s \
    file:[NSString stringWithCString:__FILE__ encoding:NSUTF8StringEncoding] \
    line:__LINE__ \
    function:[NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding]];

#define TPPLOG_ERROR(s) \
  [Log errorMessage:s \
    file:[NSString stringWithCString:__FILE__ encoding:NSUTF8StringEncoding] \
    line:__LINE__ \
    function:[NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding]];

#endif

#ifndef Simplified_TPPLOG_h
#define Simplified_TPPLOG_h

// Use debug logging by default so normal Objective-C diagnostics do not reach Crashlytics.
#define TPPLOG(s) \
  [Log debugMessage:[NSString stringWithFormat:@"%@: %@", \
    [NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding], s]];

#define TPPLOG_F(s, ...) \
  [Log debugMessage:[NSString stringWithFormat:@"%@: %@", \
    [NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding], \
    [NSString stringWithFormat:s, __VA_ARGS__]]];

// Use these macros for Objective-C conditions that should remain visible in production diagnostics.
#define TPPLOG_WARN(s) \
  [Log warnMessage:[NSString stringWithFormat:@"%@: %@", \
    [NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding], s]];

#define TPPLOG_ERROR(s) \
  [Log errorMessage:[NSString stringWithFormat:@"%@: %@", \
    [NSString stringWithCString:__FUNCTION__ encoding:NSUTF8StringEncoding], s]];

#endif

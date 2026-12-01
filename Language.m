#import "Language.h"

static NSBundle *stringsBundle;

NSString *AppLanguageOverride(void) {
    NSDictionary *domain = [NSUserDefaults.standardUserDefaults persistentDomainForName:NSBundle.mainBundle.bundleIdentifier];
    NSString *tag = [domain[@"AppleLanguages"] firstObject];
    NSString *code = tag ? [NSLocale localeWithLocaleIdentifier:tag].languageCode : nil;
    return code && [NSBundle.mainBundle.localizations containsObject:code] ? code : nil;
}

void SetAppLanguage(NSString *language) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (language) [defaults setObject:@[language] forKey:@"AppleLanguages"];
    else [defaults removeObjectForKey:@"AppleLanguages"];
    stringsBundle = nil;
}

NSString *AppString(NSString *key) {
    if (!stringsBundle) {
        NSBundle *app = NSBundle.mainBundle;
        NSArray *languages = [NSUserDefaults.standardUserDefaults stringArrayForKey:@"AppleLanguages"];
        NSString *language = [NSBundle preferredLocalizationsFromArray:app.localizations forPreferences:languages].firstObject;
        NSURL *url = [app URLForResource:language withExtension:@"lproj"];
        stringsBundle = url ? [NSBundle bundleWithURL:url] : app;
    }
    return [stringsBundle localizedStringForKey:key value:nil table:nil];
}

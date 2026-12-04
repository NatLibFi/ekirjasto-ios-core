#import "Palace-Swift.h"
#import "TPPCatalogFeedViewController.h"
#import "TPPConfiguration.h"
#import "TPPCatalogNavigationController.h"
#import "TPPAccountSignInViewController.h"
#import "TPPRootTabBarController.h"
#import "NSString+TPPStringAdditions.h"

@interface TPPCatalogNavigationController()

@property (nonatomic) TPPCatalogFeedViewController *const viewController;

@end


@implementation TPPCatalogNavigationController

/// Replaces the current view controllers on the navigation stack with a single
/// view controller pointed at the current catalog URL.
- (void)loadTopLevelCatalogViewController
{
  if (![NSThread isMainThread]) {
    dispatch_async(dispatch_get_main_queue(), ^{
      [self loadTopLevelCatalogViewControllerInternal];
    });
  } else {
    [self loadTopLevelCatalogViewControllerInternal];
  }
}

- (void)loadTopLevelCatalogViewControllerInternal
{
  // TODO: SIMPLY-2862
  // unfortunately it is possible to get here with a nil feed URL. This is
  // the result of an early initialization of the navigation controller
  // while the account is not yet set up. While this is definitely not
  // ideal, in my observations this seems to always be followed by
  // another `load` command once the authentication document is received.
  NSURL *urlToLoad = [TPPSettings sharedSettings].accountMainFeedURL;
  TPPLOG_F(@"urlToLoad for NYPLCatalogFeedViewController: %@", urlToLoad);
  self.viewController = [[TPPCatalogFeedViewController alloc]
                         initWithURL:urlToLoad];
  
  self.viewController.title = NSLocalizedString(@"Browse Books", nil);
  
  // Title label view is used to make sure that view's name remains visible,
  // at the top of the view, because the actual view title may be hidden.
  // Title label was added because iPads using iOS 18 or higher
  // use the floating tab bar with a regular horizontal size class.
  // On iPad iOS 26+, the floating tab bar already shows the title,
  // and the segmented control replaces the titleView in the grouped feed.
  BOOL iOS26 = NO;
  if (@available(iOS 26, *)) {
    iOS26 = YES;
    // Prevent the view from extending under the nav bar.
    self.viewController.edgesForExtendedLayout = UIRectEdgeBottom | UIRectEdgeLeft | UIRectEdgeRight;
  }
  if (!iOS26) {
    UILabel *titleViewlabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.view.frame.size.width, 150)];
    titleViewlabel.numberOfLines = 0;
    titleViewlabel.lineBreakMode = NSLineBreakByWordWrapping;
    titleViewlabel.textAlignment = NSTextAlignmentCenter;
    titleViewlabel.font = [UIFont semiBoldPalaceFontOfSize: 16];
    titleViewlabel.text = NSLocalizedString(@"Browse Books", nil);
    titleViewlabel.accessibilityTraits = UIAccessibilityTraitHeader;
    self.viewController.navigationItem.titleView = titleViewlabel;
  }

#ifdef SIMPLYE
  [self setNavigationLeftBarButtonForVC:self.viewController];
#endif

  self.viewController.navigationItem.backBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:NSLocalizedString(@"Browse Books", nil) style:UIBarButtonItemStylePlain target:nil action:nil];

  self.viewControllers = @[self.viewController];
}

#pragma mark NSObject

- (instancetype)init
{
  self = [super init];
  
  self.tabBarItem.title = NSLocalizedString(@"Browse Books", nil);
  self.tabBarItem.image = [UIImage imageNamed:@"Catalog"];
  self.tabBarItem.selectedImage = [UIImage imageNamed:@"CatalogSelected"];
  self.tabBarItem.imageInsets = UIEdgeInsetsMake(4.0, 0.0, -7.0, 0.0);
  self.navigationItem.title = NSLocalizedString(@"Browse Books", nil);
  
  [self loadTopLevelCatalogViewController];
  
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(currentAccountChanged) name:NSNotification.TPPCurrentAccountDidChange object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(syncBegan) name:NSNotification.TPPSyncBegan object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(syncEnded) name:NSNotification.TPPSyncEnded object:nil];
  [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(didSignOut) name:NSNotification.TPPDidSignOut object:nil];

  return self;
}

- (void)dealloc
{
  [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)currentAccountChanged
{
  [self loadTopLevelCatalogViewController];
}

- (void)syncBegan
{
  self.navigationItem.leftBarButtonItem.enabled = NO;
  self.viewController.navigationItem.leftBarButtonItem.enabled = NO;
}

- (void)syncEnded
{
  self.navigationItem.leftBarButtonItem.enabled = YES;
  self.viewController.navigationItem.leftBarButtonItem.enabled = YES;
}

#ifdef SIMPLYE
- (void)updateCatalogFeedSettingCurrentAccount:(Account *)account
{
  [account loadAuthenticationDocumentUsingSignedInStateProvider:nil completion:^(BOOL success) {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (success) {
        [AccountsManager shared].currentAccount = account;
        [self updateFeedAndRegistryOnAccountChange];
      } else {
        NSString *title = NSLocalizedString(@"Error Loading Library", @"Title for alert related to error loading library authentication doc");
        NSString *msg = NSLocalizedString(@"We can’t get your library right now. Please close and reopen the app to try again.", @"Message for alert related to error loading library authentication doc");
        UIAlertController *alert = [TPPAlertUtils
                                    alertWithTitle:title
                                    message:msg];
        [self presentViewController:alert
                           animated:YES
                         completion:nil];
      }
    });
  }];
}
#endif

- (void)updateFeedAndRegistryOnAccountChange
{
  Account *account = [[AccountsManager sharedInstance] currentAccount];
  __block NSURL *mainFeedUrl = [NSURL URLWithString:account.catalogUrl];

  void (^completion)(void) = ^() {
    [[TPPSettings sharedSettings] setAccountMainFeedURL:mainFeedUrl];
    [UIApplication sharedApplication].delegate.window.tintColor = [TPPConfiguration mainColor];
    
    [[NSNotificationCenter defaultCenter]
     postNotificationName:NSNotification.TPPCurrentAccountDidChange
     object:nil];
  };

  TPPUserAccount * const user = TPPUserAccount.sharedAccount;
  
  if (user.authDefinition.needsAgeCheck) {
    // Note: this block is not used for E-kirjasto app,
    // as the age is currently checked at authentication phase
    // and the catalog is available for all authenticated users
    
    [[[AccountsManager shared] ageCheck] verifyCurrentAccountAgeRequirementWithUserAccountProvider:[TPPUserAccount sharedAccount]
                                                                     currentLibraryAccountProvider:[AccountsManager shared]
                                                                                        completion:^(BOOL isOfAge)  {
      [TPPMainThreadRun asyncIfNeeded: ^{
        mainFeedUrl = [user.authDefinition coppaURLWithIsOfAge:isOfAge];
        completion();
      }];
    }];
    
  } else if (user.catalogRequiresAuthentication) {
    // Note: this block is not used for E-kirjasto app,
    // as the catalog can be browsed without logging in
    
    if (!user.isSignedIn) {
      // user is logged out, show the login view
      // Note: this EkirjastoLoginView logic was most likely
      // implemented here just by manually replacing the old Palace code,
      // but it probably was never tested very carefully,
      // as we do not have this feature in E-kirjasto app
      //[EkirjastoLoginViewControllerC showWithNavController:nil dismissHandler:^{
      //  [TPPMainThreadRun asyncIfNeeded:completion];
      //}];
    }
    
  } else {
    [TPPMainThreadRun asyncIfNeeded:completion];
  }
}

- (void)viewDidLoad
{
  [super viewDidLoad];

  // Prevent the navigation bar from auto-hiding on scroll
  self.hidesBarsOnSwipe = NO;

  // On iPad iOS 26, hide the nav bar background to match the SwiftUI tabs
  // (My Books, Favorites) which use .toolbarBackground(.hidden).
  // The view's own backgroundColor provides the solid area below the tab bar.
  if (@available(iOS 26, *)) {
    if (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
      UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
      [appearance configureWithTransparentBackground];
      self.navigationBar.standardAppearance = appearance;
      self.navigationBar.scrollEdgeAppearance = appearance;
      self.navigationBar.compactAppearance = appearance;
      self.navigationBar.compactScrollEdgeAppearance = appearance;
    } else {
      // On iPhone iOS 26, force an opaque nav bar so content
      // doesn't show through the Liquid Glass translucency.
      UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
      [appearance configureWithOpaqueBackground];
      appearance.backgroundColor = [TPPConfiguration backgroundColor];
      self.navigationBar.standardAppearance = appearance;
      self.navigationBar.scrollEdgeAppearance = appearance;
      self.navigationBar.compactAppearance = appearance;
      self.navigationBar.compactScrollEdgeAppearance = appearance;
    }
  }

  TPPSettings *settings = [TPPSettings sharedSettings];
  if (settings.userHasSeenWelcomeScreen) {
    Account *account = [[AccountsManager sharedInstance] currentAccount];

    __block NSURL *mainFeedUrl = [NSURL URLWithString:account.catalogUrl];
    void (^completion)(void) = ^() {
      [[TPPSettings sharedSettings] setAccountMainFeedURL:mainFeedUrl];
      [UIApplication sharedApplication].delegate.window.tintColor = [TPPConfiguration mainColor];
      // TODO: SIMPLY-2862 should this be posted only if actually different?
      [[NSNotificationCenter defaultCenter]
      postNotificationName:NSNotification.TPPCurrentAccountDidChange
      object:nil];
    };

    if (TPPUserAccount.sharedAccount.authDefinition.needsAgeCheck) {
      [[[AccountsManager shared] ageCheck] verifyCurrentAccountAgeRequirementWithUserAccountProvider:[TPPUserAccount sharedAccount]
                                                                       currentLibraryAccountProvider:[AccountsManager shared]
                                                                                          completion:^(BOOL isOfAge) {
        dispatch_async(dispatch_get_main_queue(), ^{
          mainFeedUrl = [TPPUserAccount.sharedAccount.authDefinition coppaURLWithIsOfAge:isOfAge];
          completion();
        });
      }];
    } else {
      completion();
    }
  }
}

- (void)viewDidAppear:(BOOL)animated
{
  [super viewDidAppear:animated];
  
  if (UIAccessibilityIsVoiceOverRunning()) {
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
  }

  TPPSettings *settings = [TPPSettings sharedSettings];
  
  if (settings.testLoginFlowActive) {
    TPPLOG(@"Test login flow is active, not showing welcome screen");
    return;
  }
  
  if (!settings.userHasSeenWelcomeScreen  || TPPConfiguration.registryChanged) {
    Account *currentAccount = [[AccountsManager sharedInstance] currentAccount];

    __block NSURL *mainFeedUrl = [NSURL URLWithString:currentAccount.catalogUrl];
    void (^completion)(void) = ^() {
      NSArray* accounts = [[AccountsManager sharedInstance] accounts:nil];
      //int count = [accounts count];
      [[TPPSettings sharedSettings] setAccountMainFeedURL:mainFeedUrl];
      [UIApplication sharedApplication].delegate.window.tintColor = [TPPConfiguration mainColor];
      
      TPPWelcomeScreenViewController *welcomeScreenVC = [[TPPWelcomeScreenViewController alloc] initWithCompletion:^(Account *const account) {
        if (![NSThread isMainThread]) {
          dispatch_async(dispatch_get_main_queue(), ^{
            [self welcomeScreenCompletionHandlerForAccount:account];
          });
        } else {
          [self welcomeScreenCompletionHandlerForAccount:account];
        }
      }];

      // Present onboarding screens above the welcome screen.
      UIViewController *onboardingVC = [TPPOnboardingViewController makeSwiftUIViewWithDismissHandler:^{
        [[self presentedViewController] dismissViewControllerAnimated:YES completion:^{
#ifdef FEATURE_DRM_CONNECTOR
          if ([AdobeCertificate.defaultCertificate hasExpired] == YES) {
            [vc safelyPresentViewController:[TPPAlertUtils expiredAdobeDRMAlert] animated:YES completion:nil];
          }
#endif
        }];
          if([accounts count] == 1){
            Account* account = [accounts firstObject];
            if (![NSThread isMainThread]) {
              dispatch_async(dispatch_get_main_queue(), ^{
                [self welcomeScreenCompletionHandlerForAccount:account];
              });
            } else {
              [self welcomeScreenCompletionHandlerForAccount:account];
            }
          }

      }];
      
      // Update current registry hash if registry changed
      if (TPPConfiguration.registryChanged) {
        [TPPConfiguration updateSavedeRegistryKey];
      }
      
      
      if([accounts count] == 1) {
        TPPRootTabBarController *vc = [TPPRootTabBarController sharedController];
        [vc safelyPresentViewController:onboardingVC animated:YES completion:nil];
        
      }else{
        UINavigationController *navController = [[UINavigationController alloc] initWithRootViewController:welcomeScreenVC];
        
        [navController setModalPresentationStyle:UIModalPresentationFullScreen];
        [navController setModalTransitionStyle:UIModalTransitionStyleCrossDissolve];
        TPPRootTabBarController *vc = [TPPRootTabBarController sharedController];
        [vc safelyPresentViewController:navController animated:YES completion:nil];

        [vc safelyPresentViewController:onboardingVC animated:YES completion:nil];
      }
      

    };
    if (TPPUserAccount.sharedAccount.authDefinition.needsAgeCheck) {
      [[[AccountsManager shared] ageCheck] verifyCurrentAccountAgeRequirementWithUserAccountProvider:[TPPUserAccount sharedAccount]
                                                                       currentLibraryAccountProvider:[AccountsManager shared]
                                                                                          completion:^(BOOL isOfAge) {
        mainFeedUrl = [TPPUserAccount.sharedAccount.authDefinition coppaURLWithIsOfAge:isOfAge];
        [[AccountsManager shared] onAccountsHaveLoadedWithLoaded:^{
          completion();
        }];
        
      }];
    } else {
      [[AccountsManager shared] onAccountsHaveLoadedWithLoaded:^{
        completion();
      }];
    }
  }
}

- (void)welcomeScreenCompletionHandlerForAccount:(Account *const)account
{
  [[TPPSettings sharedSettings] setUserHasSeenWelcomeScreen:YES];
  [AccountsManager sharedInstance].currentAccount = account;
  [self updateFeedAndRegistryOnAccountChange];
  [self dismissViewControllerAnimated:YES completion:nil];
}

@end

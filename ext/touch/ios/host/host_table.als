;;; ext/touch/ios/host/host_table.als -- The message table: names, constants and shared cells, filled once before main().

;; Selectors and classes in slot order, with a space after each. test_ios_host.aln checks them against the fields of Host.
(const-cstr selector-names "alloc new init copy autorelease respondsToSelector: performWithoutAnimation: instanceMethodSignatureForSelector: invocationWithMethodSignature: setSelector: setArgument:atIndex: invokeWithTarget: getReturnValue: objectAtIndex: array dictionary setAnimationsEnabled: areAnimationsEnabled dataWithLength: URL absoluteString bytes length containsObject: invalidate onTick: presentedViewController dismissSheet:instance:epoch:depth: arrayWithCapacity: defaultCenter contentSizeCategoryDidChange: addObserver:selector:name:object: keyboardWillChangeFrame: keyboardWillHide: setWithArray: dispatchCommittedEffects isEqualToString: generalPasteboard setString: URLWithString: sharedApplication openURL:options:completionHandler: addObject: initWithActivityItems:applicationActivities: setCompletionWithItemsHandler: popoverPresentationController setSourceView: bounds setSourceRect: setPermittedArrowDirections: presentViewController:animated:completion: arrayWithObjects:count: registerNativeEffectService:handler: dataWithBytes:length: selectionChanged initWithStyle: impactOccurred viewDidAppear: viewDidLoad systemBackgroundColor setBackgroundColor: overrideUserInterfaceStyle mutableBytes setLength: setNumberOfLines: monospacedSystemFontOfSize:weight: setFont: whiteColor setTextColor: colorWithRed:green:blue:alpha: layer setCornerRadius: setMasksToBounds: setTextAlignment: superview addSubview: stringWithFormat: setText: safeAreaInsets setFrame: bringSubviewToFront: removeFromSuperview userInfo viewIfLoaded window CGRectValue convertRect:fromView: sendViewportRequestReset: viewSafeAreaInsetsDidChange traitCollection displayScale viewDidLayoutSubviews removeAllObjects class isKindOfClass: endRefreshing locationInView: translationInView: velocityInView: scale state isOn setOn:animated: markedTextRange text contentOffset count lastObject topPresentationSheet activeInstanceId tag isDescendantOfView: displayLinkWithTarget:selector: setPreferredFrameRateRange: mainRunLoop addToRunLoop:forMode: timestamp begin setDisableActions: setAlpha: setTransform: setBounds: setCenter: commit removeObserver: invalidateAndCancel isEqual: setAccessibilityLabel: dealloc buttonTouchDown: buttonTouchUp: touchFired: controlChanged: topPresentationOverlay dismissPresentation: dataUsingEncoding: setDelegate: isFirstResponder resignFirstResponder accessibilityLabel instanceMethodForSelector: cancel presentingViewController dismissViewControllerAnimated:completion: removeLastObject buttonWithType: labelColor setTitleColor:forState: tertiaryLabelColor addTarget:action:forControlEvents: setEnabled: setContentMode: setContentInsetAdjustmentBehavior: clipsToBounds accessibilityTraits isEnabled setAccessibilityTraits: setAccessibilityElementsHidden: firstObject accessibilityElementsHidden setIsAccessibilityElement: subviews setGestureRecognizers: setImage: setClipsToBounds: setHidden: isUserInteractionEnabled setUserInteractionEnabled: isOpaque setOpaque: backgroundColor setTintColor: setTag: setAutoresizingMask: contents setContents: setShadowOpacity: setZPosition: setBorderWidth: cornerCurve setCornerCurve: borderColor setBorderColor: shadowRadius setShadowRadius: shadowOffset setShadowOffset: shadowColor setShadowColor: setShadowPath: setMask: removeAllAnimations setAccessibilityViewIsModal: setAccessibilityIdentifier: setAccessibilityValue: setAccessibilityHint: setNeedsDisplay insertSubview:atIndex: center contentSize setContentSize: cornerRadius separatorColor colorWithAlphaComponent: CGColor systemBlueColor insertObject:atIndex: insertSubview:belowSubview: insertSubview:aboveSubview: removeObjectIdenticalTo: animationKeys alpha indexOfObjectIdenticalTo: setSecureTextEntry: setKeyboardType: setAutocapitalizationType: setAutocorrectionType: setReturnKeyType: beginRefreshing blackColor systemGroupedBackgroundColor setOverrideUserInterfaceStyle: setNeedsStatusBarAppearanceUpdate effectWithStyle: initWithEffect: clearColor secondarySystemFillColor initWithMass:stiffness:damping:initialVelocity: initWithAnimationCurve: initWithDuration:timingParameters: addAnimations: addCompletion: startAnimation removeAnimationForKey: transform titleForState: setTitle:forState: setPlaceholder: image substringFromIndex: contentMode hasPrefix: objectForKey: imageNamed: setTotalCostLimit: size setObject:forKey:cost: setName: setQualityOfService: setMaxConcurrentOperationCount: imageWithContentsOfFile: addOperationWithBlock: mainBundle pathForResource:ofType: imageByPreparingForDisplay initWithBytes:length:encoding: configurationWithPointSize:weight: systemImageNamed:withConfiguration: imageWithRenderingMode: setObject:forKey: setWithCapacity: ephemeralSessionConfiguration setHTTPCookieAcceptPolicy: setURLCache: sessionWithConfiguration:delegate:delegateQueue: statusCode imageWithData: CGImage dataTaskWithURL:completionHandler: resume unsignedLongLongValue boundingRectWithSize:options:attributes:context: lineHeight numberWithUnsignedLongLong: defaultMetrics scaledValueForValue: systemFontOfSize:weight: dictionaryWithObjects:forKeys:count: removeTarget:action:forControlEvents: initWithTarget:action: setNumberOfTapsRequired: setMinimumPressDuration: setAllowableMovement: setDirection: requireGestureRecognizerToFail: removeGestureRecognizer: addGestureRecognizer: snapshotViewAfterScreenUpdates: frame animateWithDuration:delay:options:animations:completion: initWithDuration:dampingRatio:animations: setModalPresentationStyle: setModalInPresentation: setScrollsToTop: sheetPresentationController maximumDetentValue customDetentWithIdentifier:resolver: mediumDetent setDetents: setSelectedDetentIdentifier: setPrefersGrabberVisible: null initWithFrame: layoutIfNeeded colorWithWhite:alpha: secondarySystemBackgroundColor tintColor setCountLimit: isMainThread becomeFirstResponder titleLabel font animateWithDuration:delay:usingSpringWithDamping:initialSpringVelocity:options:animations:completion: unsignedIntValue setContentOffset:animated: stopScrollingAndZooming isScrollEnabled setScrollEnabled: view setRefreshControl: host initWithPolicyMask:slabConfig: initWithProfile:policyMask:slabConfig: ")
(const-cstr class-names "CADisplayLink CATransaction NSArray NSBundle NSCache NSData NSDictionary NSHTTPURLResponse NSMutableArray NSMutableData NSMutableDictionary NSMutableSet NSNotificationCenter NSNull NSNumber NSOperationQueue NSRunLoop NSSet NSString NSThread NSURL NSURLSession NSURLSessionConfiguration UIActivityViewController UIApplication UIBlurEffect UIButton UIColor UIControl UICubicTimingParameters UIFont UIFontMetrics UIGestureRecognizer UIImage UIImageSymbolConfiguration UIImageView UIImpactFeedbackGenerator UILabel UILongPressGestureRecognizer UIPanGestureRecognizer UIPasteboard UIPinchGestureRecognizer UIRefreshControl UIScrollView UISelectionFeedbackGenerator UISheetPresentationControllerDetent UISpringTimingParameters UISwipeGestureRecognizer UISwitch UITapGestureRecognizer UITextField UIView UIViewPropertyAnimator UIVisualEffectView UIViewController NSInvocation NSObject ")

(extern-c s_sym ((i i64)) -> i64 "am_host_s_sym")
(extern-c s_const ((i i64)) -> i64 "am_host_s_const")

(def- put-slot ((m c-ptr) (i i64) (v i64)) -> i64 (ptr-put-i64! (ptr-cast m (ptr i64 mut)) i v) (return 0))

;; Resolves each name of a list into the slots from at0 on. 0, or -1 for a list that is not n names. Two leaves, since --verify-ir
;; refuses a constant as an argument of a leaf that also stores through another one.
(def- fill-selectors ((m i64) (at0 i64) (n i64)) -> i64
  (local-buf name 128)
  (let ((i i64 0) (p i64 0) (k i64 0))
    (while (< p (len selector-names))
      (let ((ch i64 (at selector-names p)))
        (if (or (= i n) (>= k 128)) (return (if (and (= i n) (= ch 0)) 0 -1)))
        (if (= ch 32) (set! ch 0))
        (put! name k ch) (set! k (+ k 1))
        (if (= ch 0) (progn (call-leaf put-slot m (+ at0 i) (c_sel name)) (set! i (+ i 1)) (set! k 0))))
      (set! p (+ p 1)))
    (return -1)))
(def- fill-classes ((m i64) (at0 i64) (n i64)) -> i64
  (local-buf name 128)
  (let ((i i64 0) (p i64 0) (k i64 0))
    (while (< p (len class-names))
      (let ((ch i64 (at class-names p)))
        (if (or (= i n) (>= k 128)) (return (if (and (= i n) (= ch 0)) 0 -1)))
        (if (= ch 32) (set! ch 0))
        (put! name k ch) (set! k (+ k 1))
        (if (= ch 0) (progn (call-leaf put-slot m (+ at0 i) (c_class name)) (set! i (+ i 1)) (set! k 0))))
      (set! p (+ p 1)))
    (return -1)))

;; Creates the process table, 0 without memory. optional is the build's own function list, borrowed for good.
(def- table-new ((optional i64)) -> i64
  (let* ((m i64 (c_calloc 1 (offsetof Host controller)))
         (d i64 (c_calloc 1 32))
         (cells i64 (c_calloc 1 (sizeof Cells)))
         (i i64 0))
    (if (or (= m 0) (= d 0) (= cells 0))
      (progn (c_free m) (c_free d) (c_free cells) (return 0)))
    (while (< i 4) (call-leaf put-slot m i (s_sym i)) (set! i (+ i 1)))
    (call-leaf block-descriptor-fill d)
    (call-leaf put-slot m (/ (offsetof Host descriptor) 8) d)
    (call-leaf put-slot m (/ (offsetof Host cells) 8) cells)
    (call-leaf put-slot m (/ (offsetof Host optional) 8) optional)
    ;; Objects, traits and font weights are all 8 bytes.
    (set! i 0)
    (while (< i 24)
      (call-leaf put-slot m (+ (/ (offsetof Host weights) 8) i) (call-leaf load-word (s_const i)))
      (set! i (+ i 1)))
    (call-leaf put-slot m (/ (offsetof Host slab_max) 8) (s_const 24))
    (if (!= (call-leaf fill-selectors m (/ (offsetof Host alloc) 8) (/ (- (offsetof Host class_cadisplay_link) (offsetof Host alloc)) 8)) 0) (return 0))
    (if (!= (call-leaf fill-classes m (/ (offsetof Host class_cadisplay_link) 8) 57) 0) (return 0))
    (return m)))

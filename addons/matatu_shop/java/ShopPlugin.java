package com.theangrybot254.shop;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;

import androidx.annotation.NonNull;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.AgeRestrictedTreatment;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Google Play purchases and Google ads for the game. The rules live in scripts/shop/, this only carries messages.
 * scripts/tester/pretend_store.gd has the same calls and signals: change both together.
 */
public class ShopPlugin extends GodotPlugin {
	private static final String TAG = "MatatuShop";
	private static final long FRESH = 55 * 60 * 1000L;       // Google lets an ad wait for an hour
	private static final long FIRST_WAIT = 60 * 1000L;
	private static final long LONGEST_WAIT = 16 * 60 * 1000L;

	private final Handler ui = new Handler(Looper.getMainLooper());

	// Everything below is used on the main thread only, apart from what is volatile.
	private BillingClient billing;
	private final Map<String, ProductDetails> goods = new HashMap<>();
	private List<String> wanted = new ArrayList<>();

	private String rewardId = "";
	private String fullId = "";
	private boolean teen = true;
	private volatile boolean consentAsked = false;
	private boolean adsStarted = false;
	private RewardedAd reward;
	private InterstitialAd full;
	private volatile long rewardAt = 0;                      // when it was loaded, 0 while there is none
	private volatile long fullAt = 0;
	private volatile boolean showing = false;
	private long consentWait = FIRST_WAIT;
	private long rewardWait = FIRST_WAIT;
	private long fullWait = FIRST_WAIT;

	public ShopPlugin(Godot godot) {
		super(godot);
	}

	@NonNull
	@Override
	public String getPluginName() {
		return "MatatuShop";
	}

	@NonNull
	@Override
	public Set<SignalInfo> getPluginSignals() {
		return new HashSet<>(Arrays.asList(
				new SignalInfo("goods_in", String.class),
				new SignalInfo("owned_in", String.class, String.class),
				new SignalInfo("shop_said", String.class),
				new SignalInfo("ad_over", String.class, Boolean.class)));
	}

	/** A payment may have arrived while the game was in the background. */
	@Override
	public void onMainResume() {
		ui.post(() -> {
			if (billing != null && billing.isReady()) {
				askOwned();
			}
		});
	}

	@Override
	public void onMainDestroy() {
		ui.removeCallbacksAndMessages(null);
		if (billing != null) {
			billing.endConnection();
			billing = null;
		}
	}

	// ---- Purchases

	@UsedByGodot
	public void openStore(String ids) {
		ui.post(() -> {
			wanted = Arrays.asList(ids.split(","));
			if (billing == null) {
				billing = BillingClient.newBuilder(getActivity())
						.setListener(this::onBought)
						.enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
						.enableAutoServiceReconnection()
						.build();
			}
			if (billing.isReady()) {
				askGoods();
				return;
			}
			billing.startConnection(new BillingClientStateListener() {
				@Override
				public void onBillingSetupFinished(@NonNull BillingResult r) {
					if (fine(r)) {
						ui.post(() -> askGoods());
					} else {
						say("away", r);
					}
				}

				@Override
				public void onBillingServiceDisconnected() {
				}
			});
		});
	}

	private void askGoods() {
		if (billing == null) {
			return;
		}
		List<QueryProductDetailsParams.Product> list = new ArrayList<>();
		for (String id : wanted) {
			list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(BillingClient.ProductType.INAPP).build());
		}
		billing.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(), (r, found) -> ui.post(() -> {
			if (!fine(r)) {
				say("away", r);
				return;
			}
			JSONObject prices = new JSONObject();
			for (ProductDetails d : found.getProductDetailsList()) {
				ProductDetails.OneTimePurchaseOfferDetails offer = d.getOneTimePurchaseOfferDetails();
				if (offer == null) {
					continue;
				}
				goods.put(d.getProductId(), d);
				try {
					prices.put(d.getProductId(), offer.getFormattedPrice());
				} catch (JSONException e) {
					Log.w(TAG, "No price for " + d.getProductId());
				}
			}
			emitSignal("goods_in", prices.toString());
			askOwned();
		}));
	}

	@UsedByGodot
	public void restore() {
		ui.post(() -> {
			if (billing != null && billing.isReady()) {
				askOwned();
			} else {
				emitSignal("shop_said", "away");
			}
		});
	}

	private void askOwned() {
		if (billing == null) {
			return;
		}
		billing.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(), (r, found) -> ui.post(() -> {
			if (!fine(r)) {
				say("away", r);
				return;
			}
			Set<String> have = new HashSet<>();
			Set<String> paying = new HashSet<>();
			for (Purchase p : found) {
				if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
					have.addAll(p.getProducts());
					thank(p);
				} else if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) {
					paying.addAll(p.getProducts());
				}
			}
			emitSignal("owned_in", String.join(",", have), String.join(",", paying));
		}));
	}

	/** Google gives the money back after three days unless the game says that the purchase has arrived. Tried again at every start. */
	private void thank(Purchase p) {
		if (p.isAcknowledged() || billing == null) {
			return;
		}
		billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.getPurchaseToken()).build(), r -> {
			if (!fine(r)) {
				Log.w(TAG, "Not acknowledged: " + r.getDebugMessage());
			}
		});
	}

	@UsedByGodot
	public void buy(String id) {
		ui.post(() -> {
			Activity a = getActivity();
			ProductDetails d = goods.get(id);
			if (a == null || billing == null || d == null) {
				emitSignal("shop_said", "failed");
				return;
			}
			BillingFlowParams.ProductDetailsParams.Builder one = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d);
			ProductDetails.OneTimePurchaseOfferDetails offer = d.getOneTimePurchaseOfferDetails();
			if (offer != null && offer.getOfferToken() != null && !offer.getOfferToken().isEmpty()) {
				one.setOfferToken(offer.getOfferToken());
			}
			BillingResult r = billing.launchBillingFlow(a, BillingFlowParams.newBuilder().setProductDetailsParamsList(Collections.singletonList(one.build())).build());
			if (!fine(r)) {
				onBought(r, null);
			}
		});
	}

	private void onBought(BillingResult r, List<Purchase> ignored) {
		int code = r.getResponseCode();
		if (code == BillingClient.BillingResponseCode.OK || code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
			ui.post(this::askOwned);
		} else {
			say(code == BillingClient.BillingResponseCode.USER_CANCELED ? "cancelled" : "failed", r);
		}
	}

	private static boolean fine(BillingResult r) {
		return r.getResponseCode() == BillingClient.BillingResponseCode.OK;
	}

	private void say(String what, BillingResult r) {
		Log.i(TAG, "Store: " + what + ", code " + r.getResponseCode() + " " + r.getDebugMessage());
		emitSignal("shop_said", what);
	}

	// ---- Ads

	/** The consent form comes first where the law asks for one. Without internet everything is tried again later. */
	@UsedByGodot
	public void startAds(boolean isTeen, String rewardUnit, String fullUnit) {
		ui.post(() -> {
			teen = isTeen;
			rewardId = rewardUnit;
			fullId = fullUnit;
			askConsent();
		});
	}

	private void askConsent() {
		Activity a = getActivity();
		if (a == null) {
			return;
		}
		ConsentInformation info = UserMessagingPlatform.getConsentInformation(a);
		ConsentRequestParameters params = new ConsentRequestParameters.Builder().setTagForUnderAgeOfConsent(teen).build();
		info.requestConsentInfoUpdate(a, params, () -> {
			consentAsked = true;
			UserMessagingPlatform.loadAndShowConsentFormIfRequired(a, e -> {
				if (e != null) {
					Log.i(TAG, "Consent form: " + e.getMessage());
				}
				startSdk(info);
			});
		}, e -> {
			Log.i(TAG, "Consent: " + e.getMessage());
			startSdk(info);
			if (!adsStarted) {
				ui.postDelayed(this::askConsent, consentWait);
				consentWait = longer(consentWait);
			}
		});
		// An answer from an earlier day still counts.
		startSdk(info);
	}

	private void startSdk(ConsentInformation info) {
		Activity a = getActivity();
		if (adsStarted || a == null || !info.canRequestAds()) {
			return;
		}
		adsStarted = true;
		// The game is rated for everyone, so the ads are too, whatever the player's age.
		MobileAds.setRequestConfiguration(new RequestConfiguration.Builder()
				.setAgeRestrictedTreatment(teen ? AgeRestrictedTreatment.TEEN : AgeRestrictedTreatment.UNSPECIFIED)
				.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G)
				.build());
		new Thread(() -> MobileAds.initialize(a, status -> ui.post(() -> {
			Log.i(TAG, "Ads are ready to load");
			loadReward();
			loadFull();
		}))).start();
	}

	private static long longer(long wait) {
		return Math.min(wait * 2, LONGEST_WAIT);
	}

	private static boolean fresh(long at) {
		return at > 0 && SystemClock.elapsedRealtime() - at < FRESH;
	}

	private void loadReward() {
		Activity a = getActivity();
		if (a == null || rewardId.isEmpty()) {
			return;
		}
		RewardedAd.load(a, rewardId, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
			@Override
			public void onAdLoaded(@NonNull RewardedAd ad) {
				Log.i(TAG, "An ad that pays is ready");
				reward = ad;
				rewardAt = SystemClock.elapsedRealtime();
				rewardWait = FIRST_WAIT;
				ui.postDelayed(ShopPlugin.this::renewReward, FRESH);
			}

			@Override
			public void onAdFailedToLoad(@NonNull LoadAdError e) {
				Log.i(TAG, "No ad that pays: " + e.getMessage());
				ui.postDelayed(ShopPlugin.this::loadReward, rewardWait);
				rewardWait = longer(rewardWait);
			}
		});
	}

	private void renewReward() {
		if (reward != null && !fresh(rewardAt) && !showing) {
			reward = null;
			rewardAt = 0;
			loadReward();
		}
	}

	private void loadFull() {
		Activity a = getActivity();
		if (a == null || fullId.isEmpty()) {
			return;
		}
		InterstitialAd.load(a, fullId, new AdRequest.Builder().build(), new InterstitialAdLoadCallback() {
			@Override
			public void onAdLoaded(@NonNull InterstitialAd ad) {
				Log.i(TAG, "A full-screen ad is ready");
				full = ad;
				fullAt = SystemClock.elapsedRealtime();
				fullWait = FIRST_WAIT;
				ui.postDelayed(ShopPlugin.this::renewFull, FRESH);
			}

			@Override
			public void onAdFailedToLoad(@NonNull LoadAdError e) {
				Log.i(TAG, "No full-screen ad: " + e.getMessage());
				ui.postDelayed(ShopPlugin.this::loadFull, fullWait);
				fullWait = longer(fullWait);
			}
		});
	}

	private void renewFull() {
		if (full != null && !fresh(fullAt) && !showing) {
			full = null;
			fullAt = 0;
			loadFull();
		}
	}

	@UsedByGodot
	public boolean rewardReady() {
		return fresh(rewardAt) && !showing;
	}

	@UsedByGodot
	public boolean fullReady() {
		return fresh(fullAt) && !showing;
	}

	@UsedByGodot
	public void showReward() {
		ui.post(() -> {
			Activity a = getActivity();
			RewardedAd ad = reward;
			if (a == null || ad == null || showing) {
				emitSignal("ad_over", "reward", false);
				return;
			}
			reward = null;
			rewardAt = 0;
			showing = true;
			boolean[] earned = { false };
			ad.setFullScreenContentCallback(closing("reward", earned, this::loadReward));
			ad.show(a, item -> earned[0] = true);
		});
	}

	@UsedByGodot
	public void showFull() {
		ui.post(() -> {
			Activity a = getActivity();
			InterstitialAd ad = full;
			if (a == null || ad == null || showing) {
				emitSignal("ad_over", "full", false);
				return;
			}
			full = null;
			fullAt = 0;
			showing = true;
			ad.setFullScreenContentCallback(closing("full", new boolean[] { false }, this::loadFull));
			ad.show(a);
		});
	}

	private FullScreenContentCallback closing(String kind, boolean[] earned, Runnable next) {
		return new FullScreenContentCallback() {
			@Override
			public void onAdDismissedFullScreenContent() {
				over();
			}

			@Override
			public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
				Log.i(TAG, "The ad did not show: " + e.getMessage());
				over();
			}

			private void over() {
				showing = false;
				emitSignal("ad_over", kind, earned[0]);
				next.run();
			}
		};
	}

	/** Some countries want a way back to the consent form at any time. */
	@UsedByGodot
	public boolean privacyNeeded() {
		Activity a = getActivity();
		return a != null && consentAsked && UserMessagingPlatform.getConsentInformation(a).getPrivacyOptionsRequirementStatus() == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
	}

	@UsedByGodot
	public void showPrivacy() {
		ui.post(() -> {
			Activity a = getActivity();
			if (a != null) {
				UserMessagingPlatform.showPrivacyOptionsForm(a, e -> {
					if (e != null) {
						Log.i(TAG, "Ad choices: " + e.getMessage());
					}
				});
			}
		});
	}
}

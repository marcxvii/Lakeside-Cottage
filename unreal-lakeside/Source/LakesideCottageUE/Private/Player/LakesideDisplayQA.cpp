#include "Player/LakesideCharacter.h"

#if !UE_BUILD_SHIPPING
#include "Algo/Reverse.h"
#include "Camera/CameraComponent.h"
#include "Containers/Ticker.h"
#include "Engine/GameViewportClient.h"
#include "Engine/OverlapResult.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "HAL/FileManagerGeneric.h"
#include "HAL/IConsoleManager.h"
#include "InputKeyEventArgs.h"
#include "Core/LakesideHUD.h"
#include "Interaction/LakesideDoorActor.h"
#include "Interaction/LakesideLightActor.h"
#include "Interaction/LakesideSeatActor.h"
#include "Engine/Light.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Player/LakesideInteractComponent.h"
#include "Renovation/LakesideRepairSpotActor.h"
#include "Renovation/LakesidePaintWallActor.h"
#include "Renovation/LakesideRenovationSubsystem.h"
#include "Core/LakesideSaveGameSubsystem.h"
#include "Economy/LakesideCommissionSubsystem.h"
#include "Renovation/LakesideDirtActor.h"
#include "Renovation/LakesideInstallSlotActor.h"
#include "Renovation/LakesideCarryItemActor.h"
#include "Renovation/LakesidePlacementComponent.h"
#include "Renovation/LakesidePlacedFurnitureActor.h"
#include "Economy/LakesideWalletSubsystem.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/StaticMesh.h"
#include "PhysicsEngine/BodySetup.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Renovation/LakesideTrashActor.h"
#include "Renovation/LakesideTrashBinActor.h"
#include "EngineUtils.h"
#include "LakesideCottageUE.h"
#include "Misc/CoreDelegates.h"
#include "ProfilingDebugging/CsvProfiler.h"
#include "Components/CapsuleComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/RectLightComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "UnrealClient.h"
#include "Framework/Application/SlateApplication.h"
#include "Input/Events.h"
#include "Layout/Children.h"
#include "Widgets/SWidget.h"
#include "Widgets/SViewport.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/Layout/SScrollBar.h"
#include "Widgets/Text/STextBlock.h"

namespace LakesideDisplayQA
{
	// GetActorLabel only exists in editor builds; standalone Game targets match name or tag instead.
	static bool MatchesActorLabelOrName(const AActor* Actor, const FString& Target)
	{
		if (!Actor) return false;
#if WITH_EDITOR
		if (Actor->GetActorLabel() == Target) return true;
#endif
		if (Actor->GetActorNameOrLabel() == Target) return true;
		if (Actor->GetName() == Target) return true;
		return Actor->ActorHasTag(FName(*Target));
	}

	// Follow the painted trail with character collision, including both bridge ends.
	const FVector2D Trail[] = {
		{-17200,-4950}, {-14600,-5900}, {-11600,-6400}, {-8600,-6000},
		{-5600,-4800}, {-3200,-2800}, {-1850,-1100}, {-1050,-180},
		{-790,-120}, {-550,-120}, {-245,-120}, {-550,-120}, {-970,-120}
	};

	struct FBridgeStage
	{
		const TCHAR* Name;
		const TCHAR* GiQuality;
		const TCHAR* Bias;
		const TCHAR* Extra;
		bool bShot;
	};

	struct FRun
	{
		TWeakObjectPtr<APlayerController> Player;
		int32 Index = 0;
		int32 BridgeFrames = 0;
		int32 ProbeStage = 0;
		int32 ProbeFrame = 0;
		float Age = 0;
		float LastProgress = 0;
		float TurnStart = 0;
		double Best = DBL_MAX;
		bool bArrivalQA = false;
		bool bArrivalWalkQA = false;
		float AWStageAt = 0.f;
		float AWActionAt = 0.f;
		float AWSpawnYaw = 0.f;
		float AWWalkStartAt = 0.f;
		float AWCallAt = 0.f;
		float AWAnswerAt = 0.f;
		float AWOutdoorCm = 0.f;
		float AWOutdoorMinZ = 9999.f;
		float AWAnswerMoveCm = 0.f;
		FVector AWPrevLoc = FVector::ZeroVector;
		FVector AWAnswerLoc = FVector::ZeroVector;
		bool bAWPrevSet = false;
		bool bAWAnswered = false;
		bool bAWAnswerMoveDone = false;
		bool bAWCallShot = false;
		bool bAWRevealShot = false;
		bool bCallSeen = false;
		bool bQuietWalkShot = false;
		float CallSeenAt = 0;
		float PageAt = 10;
		int32 PageClicks = 0;
		bool bModes = false;
		bool bProfileBridge = false;
		bool bBridgeProbe = false;
		bool bLodgeShot = false;
		bool bTrashShot = false;
		bool bRenoShot = false;
		bool bSettlementShot = false;
		bool bWave1Shot = false;
		bool bWave2Shot = false;
		bool bWave3Shot = false;
		bool bWave3VerifyReload = false;
		bool bWave4Shot = false;
		bool bWave4VerifyReload = false;
		bool bSaveSlotQA = false;
		bool bSaveSlotTravelPending = false;
		bool bSaveSlotReloaded = false;
		bool bSaveSlotShotPending = false;
		int32 SaveSlotSub = 0;
		float SaveSlotStageAt = 0;
		int32 Wave3Clicks = 0;
		bool Wave3LightWasOn = false;
		int32 Wave3BalanceBefore = 0;
		int32 Wave3TryIndex = 0;
		bool Wave3KeepShotReady = false;
		int32 Wave4Clicks = 0;
		bool Wave4LightWasOn = false;
		int32 Wave4BalanceBefore = 0;
		int32 Wave4TryIndex = 0;
		bool Wave4KeepShotReady = false;
		float Wave4DeckTop = -1.0f;
		float Wave2DeckTop = -1.0f;
		float Wave2TerraceTop = -1.0f;
		bool bRepairShot = false;
		bool bRepairStandShot = false;
		bool bToolPillShot = false;
		float StandShotStart = 0.f;
		float StandShotLastClick = -1.f;
		int32 StandShotClicks = 0;
		int32 StandShotLastHits = 0;
		float StandShotInitialZ = 0.f;
		float StandShotPrevZ = 0.f;
		float StandShotMaxStep = 0.f;
		float StandShotMinZ = 1e9f;
		float StandShotMaxZ = -1e9f;
		float StandShotZBeforeLand = 0.f;
		float StandShotZAfterLand = 0.f;
		float StandShotLastSample = -1.f;
		bool bStandSettledOnPlank = false;
		bool bStandMidSinkShot = false;
		bool bStandSettleShot = false;
		bool bStandFinalShot = false;
		bool bStandLandShot = false;
		bool bStandWasSettling = false;
		bool bCleanShot = false;
		bool bCarryShot = false;
		bool bFurnitureShot = false;
		bool bGuideShot = false;
		bool bDeviceShot = false;
		bool bDeviceMouseShot = false;
		bool bDeviceScrollShot = false;
		TSharedPtr<SScrollBox> ScrollProbe;
		float ScrollEnd = 0;
		float ScrollWheelOffset = 0;
		FVector2D MouseLastPos = FVector2D::ZeroVector;
		FVector2D PendingClickPos = FVector2D::ZeroVector;
		TSet<FKey> SlateMouseButtons;
		bool bRequestedShot = false;
		FVector MoveStartMouseQA = FVector::ZeroVector;
		int32 DevicePhase = 0;
		bool bDeviceStartupChecked = false;
		FVector DeviceMoveStart;
		float DeviceYawStart = 0;

		bool TickDeviceShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			ALakesideDirtActor* Dirt = nullptr;
			for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Dirt_Porch"))) Dirt = *It;
			auto Fail = [this](const TCHAR* Reason) {
				UE_LOG(LogLakeside, Error, TEXT("DeviceQA failed phase=%d stage=%d reason=%s"), DevicePhase, ProbeStage, Reason);
				FPlatformMisc::RequestExit(false, TEXT("DeviceQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Dirt) return Fail(TEXT("missing subsystem or dirt"));
			if (!bDeviceStartupChecked) {
				bDeviceStartupChecked = true;
				if (Save->HasLoadedSave() != (DevicePhase > 0) ||
					(DevicePhase > 0 && (HUD->IsOpeningIntroVisible() || Pawn->IsOpeningIntroLocked() ||
					FVector::Dist2D(Pawn->GetActorLocation(), FVector(-675,-120,124)) > 20.f ||
					FMath::Abs(FMath::FindDeltaAngleDegrees(0.f, PC->GetControlRotation().Yaw)) > 1.f))) return Fail(TEXT("resume location or opening"));
				UE_LOG(LogLakeside, Display, TEXT("DeviceQA startup phase=%d loaded=%d location=%s"), DevicePhase, Save->HasLoadedSave(), *Pawn->GetActorLocation().ToString());
			}
			auto Key = [PC](FKey K, EInputEvent Event) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Tap = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			// Preserve the real arrival timing rather than forcing HUD private state.
			if (DevicePhase == 0 && Age < 44.f) {
				Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
				return true;
			}
			if (ProbeStage == 12) {
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("DeviceQA completed phase=%d"), DevicePhase);
				FPlatformMisc::RequestExit(false, TEXT("DeviceQA.Done")); return false;
			}
			if (ProbeFrame++ == 0) {
				RenoStageAt = Age;
				if (ProbeStage == 0 && DevicePhase == 0) { Save->ResetSaveData(); Reno->ResetAllForPreview(); }
				if (ProbeStage == 0 && (HUD->IsDeviceOpen() || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored() || PC->bShowMouseCursor))
					return Fail(TEXT("startup input"));
				if (ProbeStage == 1) Tap(EKeys::M);
				if (ProbeStage == 2) { if (DevicePhase == 3) { HUD->CloseDevice(); HUD->CloseDevice(); } else Tap(DevicePhase == 1 ? EKeys::Escape : EKeys::M); }
				if (ProbeStage == 3 || ProbeStage == 8) {
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0,0,0));
					DeviceMoveStart = Pawn->GetActorLocation(); Key(EKeys::D, IE_Pressed);
				}
				if (ProbeStage == 4 || ProbeStage == 9) DeviceYawStart = PC->GetControlRotation().Yaw;
				if (ProbeStage == 5 || ProbeStage == 10) {
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation((Dirt->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					Dirt->ResetDirtState(); Tap(EKeys::Two);
				}
				if (ProbeStage == 6) {
					Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0,90,0)); Tap(EKeys::F);
				}
				if (ProbeStage == 7) { if (DevicePhase == 3) { HUD->CloseDevice(); HUD->CloseDevice(); } else Tap(DevicePhase == 2 ? EKeys::Escape : EKeys::F); }
				if (ProbeStage == 11) {
					Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
					Tap(EKeys::F);
				}
			}
			if (ProbeFrame == 4) {
				if (ProbeStage == 1) { HUD->SetPhoneTab(1); HUD->SetShowShed(DevicePhase < 3); }
				if (ProbeStage == 6) HUD->SetOsPage(1);
				if (ProbeStage == 5 || ProbeStage == 10) Key(EKeys::LeftMouseButton, IE_Pressed);
				if (ProbeStage == 11) {
					HUD->SetOsPage(0);
					if (DevicePhase == 0 || DevicePhase >= 2) Tap(EKeys::Enter);
					if (DevicePhase == 0) {
						for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
							if (It->ActorHasTag(TEXT("M2_Dirt_Shed"))) It->SetCleanedInstant(false);
					}
					if (DevicePhase == 1) {
						for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
							if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) It->SetRepairedInstant(false);
						Tap(EKeys::F);
					}
				}
			}
			if (ProbeStage == 11 && DevicePhase == 1 && ProbeFrame == 8) Tap(EKeys::M);
			if (ProbeStage == 4 || ProbeStage == 9) {
				PC->InputKey(FInputKeyEventArgs(World->GetGameViewport()->Viewport, FInputDeviceId::CreateFromInternalId(0),
					EKeys::MouseX, 2.f, World->GetDeltaSeconds(), 1, FPlatformTime::Cycles64()));
			}
			const float Wait = (ProbeStage == 3 || ProbeStage == 8) ? .2f :
				(ProbeStage == 4 || ProbeStage == 9 || ProbeStage == 5 || ProbeStage == 10) ? .35f : 1.f;
			if (Age - RenoStageAt < Wait || ProbeFrame < 12) return true;
			if (ProbeStage == 3 || ProbeStage == 8) {
				Key(EKeys::D, IE_Released);
				if (FVector::Dist2D(DeviceMoveStart, Pawn->GetActorLocation()) < 10.f) return Fail(TEXT("movement did not resume"));
			}
			if ((ProbeStage == 4 || ProbeStage == 9) && FMath::Abs(FMath::FindDeltaAngleDegrees(DeviceYawStart, PC->GetControlRotation().Yaw)) < 1.f)
				return Fail(TEXT("look did not resume"));
			if (ProbeStage == 5 || ProbeStage == 10) {
				Key(EKeys::LeftMouseButton, IE_Released);
				if (Dirt->GetCleanProgress() <= 0 || Dirt->IsCleaned()) return Fail(TEXT("tool did not resume"));
				Dirt->ResetDirtState();
			}
			const bool bOpen = ProbeStage == 1 || ProbeStage == 6 || ProbeStage == 11;
			if (HUD->IsDeviceOpen() != bOpen || PC->bShowMouseCursor != bOpen || PC->IsMoveInputIgnored() != bOpen || PC->IsLookInputIgnored() != bOpen)
				return Fail(TEXT("device input pairing"));
			const auto ExpectedState = DevicePhase == 0 && ProbeStage < 11 ? ELakesideCommissionState::NotAccepted :
				(DevicePhase == 3 || (DevicePhase == 2 && ProbeStage == 11)) ? ELakesideCommissionState::Delivered : ELakesideCommissionState::Accepted;
			const int32 Shed = DevicePhase == 0 ? (ProbeStage == 11 ? 1 : 2) : DevicePhase == 1 && ProbeStage < 11 ? 1 : 0;
			if (Commission->GetState() != ExpectedState || Reno->GetHomeRemainingCount() != 11 || Reno->GetShedRemainingCount() != Shed ||
				Save->GetBalance() != (ExpectedState == ELakesideCommissionState::Delivered ? 1360 : 160) ||
				Save->GetToolLevel() != (ExpectedState == ELakesideCommissionState::Delivered ? 2 : 1) ||
				Save->IsBeaconLit() != (ExpectedState == ELakesideCommissionState::Delivered)) return Fail(TEXT("persistent state"));
			if (ProbeStage == 1 && (HUD->IsDesktopOpen() || HUD->GetPhoneTabIndex() != 1)) return Fail(TEXT("phone view"));
			if (ProbeStage == 6 && (!HUD->IsDesktopOpen() || HUD->GetOsPageIndex() != 1)) return Fail(TEXT("desktop view"));
			UE_LOG(LogLakeside, Display, TEXT("DeviceQA phase=%d stage=%d state=%d home=%d shed=%d balance=%d hint=%s"),
				DevicePhase, ProbeStage, (int32)Commission->GetState(), Reno->GetHomeRemainingCount(), Shed, Save->GetBalance(), *HUD->GetCommissionNextAction(HUD->IsDesktopOpen()));
			if ((DevicePhase > 0 && ProbeStage == 1) || (DevicePhase != 0 && DevicePhase != 2 && ProbeStage == 6) || (DevicePhase == 3 && (ProbeStage == 0 || ProbeStage == 7)))
				FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("device_%d_%02d"), DevicePhase, ProbeStage), true, false);
			++ProbeStage; ProbeFrame = 0; return true;
		}

		void SlateKey(FKey K, bool bDown)
		{
			const FKeyEvent Ev(K, FModifierKeysState(), FInputDeviceId::CreateFromInternalId(0), false, 0u, 0u, 0);
			if (bDown) FSlateApplication::Get().ProcessKeyDownEvent(Ev);
			else FSlateApplication::Get().ProcessKeyUpEvent(Ev);
		}

		void SlateTap(FKey K) { SlateKey(K, true); SlateKey(K, false); }

		void SlateMouseMove(FVector2D Pos, bool bSynthetic = true)
		{
			const FPointerEvent Ev(0u, Pos, MouseLastPos, SlateMouseButtons, EKeys::Invalid, 0.f, FModifierKeysState());
			FSlateApplication::Get().ProcessMouseMoveEvent(Ev, bSynthetic);
			MouseLastPos = Pos;
		}

		bool SlateMouseDown(FVector2D Pos)
		{
			SlateMouseMove(Pos);
			SlateMouseButtons.Add(EKeys::LeftMouseButton);
			const FPointerEvent Ev(0u, Pos, MouseLastPos, SlateMouseButtons, EKeys::LeftMouseButton, 0.f, FModifierKeysState());
			const bool bHandled = FSlateApplication::Get().ProcessMouseButtonDownEvent(nullptr, Ev);
			MouseLastPos = Pos;
			return bHandled;
		}

		void SlateMouseUp(FVector2D Pos)
		{
			SlateMouseButtons.Remove(EKeys::LeftMouseButton);
			const FPointerEvent Ev(0u, Pos, MouseLastPos, SlateMouseButtons, EKeys::LeftMouseButton, 0.f, FModifierKeysState());
			FSlateApplication::Get().ProcessMouseButtonUpEvent(Ev);
			MouseLastPos = Pos;
		}

		static bool WidgetTreeHasText(const TSharedPtr<SWidget>& Node, const FString& Label)
		{
			if (!Node.IsValid() || !Node->GetVisibility().IsVisible()) return false;
			if (Node->GetType() == FName(TEXT("STextBlock")))
				if (static_cast<STextBlock*>(Node.Get())->GetText().ToString() == Label) return true;
			if (FChildren* Children = Node->GetChildren())
			{
				for (int32 i = 0; i < Children->Num(); ++i)
					if (WidgetTreeHasText(Children->GetChildAt(i), Label)) return true;
			}
			return false;
		}

		static TSharedPtr<SWidget> FindSlateButton(const TSharedPtr<SWidget>& Node, const FString& Label)
		{
			if (!Node.IsValid() || !Node->GetVisibility().IsVisible()) return nullptr;
			if (Node->GetType() == FName(TEXT("SButton")) && WidgetTreeHasText(Node, Label)) return Node;
			if (FChildren* Children = Node->GetChildren())
			{
				for (int32 i = 0; i < Children->Num(); ++i)
					if (TSharedPtr<SWidget> Found = FindSlateButton(Children->GetChildAt(i), Label)) return Found;
			}
			return nullptr;
		}

		bool BeginSlateButtonClick(AHUD* BaseHUD, const FString& Label)
		{
			ALakesideHUD* HUD = Cast<ALakesideHUD>(BaseHUD);
			if (!HUD || !HUD->IsDeviceOpen()) return false;
			TSharedPtr<SWidget> Btn = FindSlateButton(HUD->GetRootWidget(), Label);
			if (!Btn.IsValid()) return false;
			const FGeometry Geo = Btn->GetCachedGeometry();
			PendingClickPos = Geo.LocalToAbsolute(Geo.GetLocalSize() * 0.5f);
			return SlateMouseDown(PendingClickPos);
		}

		bool FocusOnGameViewport(UWorld* World)
		{
			UGameViewportClient* VP = World ? World->GetGameViewport() : nullptr;
			if (!VP || !FSlateApplication::IsInitialized()) return false;
			TSharedPtr<SViewport> VPW = VP->GetGameViewportWidget();
			return VPW.IsValid() && FSlateApplication::Get().GetKeyboardFocusedWidget() == VPW;
		}


		static TSharedPtr<SWidget> FindSlateType(const TSharedPtr<SWidget>& Node, FName Type)
		{
			if (!Node.IsValid() || !Node->GetVisibility().IsVisible()) return nullptr;
			if (Node->GetType() == Type) return Node;
			if (FChildren* Children = Node->GetChildren())
				for (int32 i = 0; i < Children->Num(); ++i)
					if (auto Found = FindSlateType(Children->GetChildAt(i), Type)) return Found;
			return nullptr;
		}

		static TSharedPtr<SWidget> LastSlateText(const TSharedPtr<SWidget>& Node)
		{
			if (!Node.IsValid() || !Node->GetVisibility().IsVisible()) return nullptr;
			TSharedPtr<SWidget> Last;
			if (Node->GetType() == FName(TEXT("STextBlock"))) Last = Node;
			if (FChildren* Children = Node->GetChildren())
				for (int32 i = 0; i < Children->Num(); ++i)
					if (auto Found = LastSlateText(Children->GetChildAt(i))) Last = Found;
			return Last;
		}

		void SlateWheel(FVector2D Pos, float Delta)
		{
			SlateMouseMove(Pos);
			const FPointerEvent Ev(0u, Pos, Pos, SlateMouseButtons, EKeys::Invalid, Delta, FModifierKeysState());
			FSlateApplication::Get().ProcessMouseWheelOrGestureEvent(Ev, nullptr);
		}

		bool TickDeviceScrollShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto Fail = [this](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("DeviceScrollQA failed stage=%d frame=%d reason=%s"), ProbeStage, ProbeFrame, Why);
				FPlatformMisc::RequestExit(false, TEXT("DeviceScrollQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission) return Fail(TEXT("missing context"));
			// Allow the existing missed call and landmark messages to populate real chat content.
			if (ProbeStage == 1 && Age < 44.f) {
				Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
				return true;
			}
			if (ProbeStage == 8) {
				UE_LOG(LogLakeside, Display, TEXT("DeviceScrollQA completed"));
				FPlatformMisc::RequestExit(false, TEXT("DeviceScrollQA.Done")); return false;
			}
			++ProbeFrame;
			const bool bPhone = ProbeStage < 3 || ProbeStage == 7;
			if (ProbeFrame == 1) {
				bRequestedShot = false; ScrollProbe.Reset();
				if (ProbeStage == 6) {
					for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M2_Dirt_Shed"))) It->SetCleanedInstant(false);
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) It->SetRepairedInstant(false);
				}
				PC->SetControlRotation(FRotator(0,90,0));
				SlateTap(bPhone ? EKeys::M : EKeys::F);
			}
			if (ProbeFrame == 8) {
				if (!HUD->IsDeviceOpen() || HUD->IsDesktopOpen() == bPhone) return Fail(TEXT("open input routing"));
				if (ProbeStage == 1) SlateTap(EKeys::Enter);
				if (bPhone) { HUD->SetPhoneTab(ProbeStage == 0 ? 1 : (ProbeStage == 1 || ProbeStage == 7) ? 0 : 2); HUD->SetShowShed(false); }
				else HUD->SetOsPage(ProbeStage == 3 ? 1 : ProbeStage == 5 ? 2 : 0);
			}
			if (ProbeFrame == 10 && (ProbeStage == 4 || ProbeStage == 6)) SlateTap(EKeys::Enter);
			if (ProbeFrame == 20) {
				if (ProbeStage == 4 && Commission->GetState() != ELakesideCommissionState::Accepted) return Fail(TEXT("mail accept input"));
				if (ProbeStage == 6 && !Commission->IsDelivered()) return Fail(TEXT("mail settlement input"));
				ScrollProbe = StaticCastSharedPtr<SScrollBox>(FindSlateType(HUD->GetRootWidget(), TEXT("SScrollBox")));
				if (!ScrollProbe.IsValid()) {
					return Fail(TEXT("missing scroll container"));
				} else {
					ScrollEnd = ScrollProbe->GetScrollOffsetOfEnd();
					const auto Geo = ScrollProbe->GetCachedGeometry();
					PendingClickPos = Geo.LocalToAbsolute(Geo.GetLocalSize() * .5f);
					SlateWheel(PendingClickPos, -100.f);
				}
			}
			if (ProbeFrame == 60 && ScrollProbe.IsValid()) {
				ScrollWheelOffset = ScrollProbe->GetScrollOffset();
				if (ScrollEnd > 1 && FMath::Abs(ScrollWheelOffset - ScrollEnd) > 2.f) return Fail(TEXT("wheel did not reach end"));
				SlateWheel(PendingClickPos, 100.f);
			}
			if (ProbeFrame == 100 && ScrollProbe.IsValid() && ScrollEnd > 1) {
				if (ScrollProbe->GetScrollOffset() > 2.f) return Fail(TEXT("wheel did not return to top"));
				auto Bar = StaticCastSharedPtr<SScrollBar>(FindSlateType(ScrollProbe, TEXT("SScrollBar")));
				if (!Bar.IsValid()) return Fail(TEXT("missing scrollbar"));
				const auto Geo = Bar->GetCachedGeometry();
				PendingClickPos = Geo.LocalToAbsolute(FVector2D(Geo.GetLocalSize().X * .5f, Geo.GetLocalSize().Y * Bar->ThumbSizeFraction() * .5f));
				if (!SlateMouseDown(PendingClickPos)) return Fail(TEXT("scrollbar down unhandled"));
			}
			if (ProbeFrame == 104 && ScrollProbe.IsValid() && ScrollEnd > 1) {
				auto Bar = FindSlateType(ScrollProbe, TEXT("SScrollBar"));
				if (!Bar.IsValid() || !Bar->HasMouseCapture()) return Fail(TEXT("scrollbar did not capture drag"));
				const auto Geo = Bar->GetCachedGeometry();
				PendingClickPos = Geo.LocalToAbsolute(FVector2D(Geo.GetLocalSize().X * .5f, Geo.GetLocalSize().Y));
				// Slate intentionally suppresses synthetic moves while a widget owns capture.
				SlateMouseMove(PendingClickPos, false);
			}
			if (ProbeFrame == 108 && ScrollProbe.IsValid() && ScrollEnd > 1) SlateMouseUp(PendingClickPos);
			if (ProbeFrame == 140) {
				if (ScrollProbe.IsValid()) {
					UE_LOG(LogLakeside, Display, TEXT("DeviceScrollQA dragcheck stage=%d end=%.2f actual=%.2f"), ProbeStage, ScrollEnd, ScrollProbe->GetScrollOffset());
					if (ScrollEnd > 1 && FMath::Abs(ScrollProbe->GetScrollOffset() - ScrollEnd) > 2.f) return Fail(TEXT("drag did not reach end"));
					auto LastText = LastSlateText(ScrollProbe);
					if (!LastText.IsValid()) return Fail(TEXT("missing final text"));
					const auto TextGeo = LastText->GetCachedGeometry();
					const auto ViewGeo = ScrollProbe->GetCachedGeometry();
					const FVector2D Bottom = ViewGeo.AbsoluteToLocal(TextGeo.LocalToAbsolute(TextGeo.GetLocalSize()));
					if (Bottom.Y > ViewGeo.GetLocalSize().Y + 2.f || Bottom.Y < 0.f) return Fail(TEXT("last text clipped at end"));
					UE_LOG(LogLakeside, Display, TEXT("DeviceScrollQA stage=%d end=%.2f wheel=%.2f drag=%.2f"),
						ProbeStage, ScrollEnd, ScrollWheelOffset, ScrollProbe->GetScrollOffset());
				}
				if (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 6 || ProbeStage == 7) {
					FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("scroll_%02d_bottom"), ProbeStage), true, false);
				}
			}
			if (ProbeFrame == 150) {
				if (FScreenshotRequest::IsScreenshotRequested()) { --ProbeFrame; return true; }
				SlateTap(EKeys::Escape);
			}
			if (ProbeFrame == 154) {
				if (HUD->IsDeviceOpen() || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored() || PC->bShowMouseCursor || !FocusOnGameViewport(World))
					return Fail(TEXT("close focus or input"));
				Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
				DeviceMoveStart = Pawn->GetActorLocation(); DeviceYawStart = PC->GetControlRotation().Yaw;
				SlateKey(EKeys::D, true);
			}
			if (ProbeFrame > 154 && ProbeFrame < 165)
				PC->InputKey(FInputKeyEventArgs(World->GetGameViewport()->Viewport, FInputDeviceId::CreateFromInternalId(0), EKeys::MouseX, 2.f, World->GetDeltaSeconds(), 1, FPlatformTime::Cycles64()));
			if (ProbeFrame == 170) {
				SlateKey(EKeys::D, false);
				if (FVector::Dist2D(DeviceMoveStart, Pawn->GetActorLocation()) < 5.f || FMath::Abs(FMath::FindDeltaAngleDegrees(DeviceYawStart, PC->GetControlRotation().Yaw)) < 1.f)
					return Fail(TEXT("movement or look did not resume"));
				Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
				UE_LOG(LogLakeside, Display, TEXT("DeviceScrollQA stage=%d closed ok"), ProbeStage);
				++ProbeStage; ProbeFrame = 0;
			}
			return true;
		}

		bool TickDeviceMouseShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			ALakesideDirtActor* Dirt = nullptr;
			for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Dirt_Porch"))) Dirt = *It;
			auto Fail = [this](const TCHAR* Reason) {
				UE_LOG(LogLakeside, Error, TEXT("DeviceMouseQA failed stage=%d frame=%d reason=%s"), ProbeStage, ProbeFrame, Reason);
				FPlatformMisc::RequestExit(false, TEXT("DeviceMouseQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Dirt) return Fail(TEXT("missing subsystem or dirt"));
			if (ProbeFrame == 0) {
				RenoStageAt = Age;
				bRequestedShot = false;
				UE_LOG(LogLakeside, Display, TEXT("DeviceMouseQA begin stage=%d age=%.2f"), ProbeStage, Age);
			}
			++ProbeFrame;
			auto ClickAt = [this, HUD, &Fail](int32 DownFrame, int32 UpFrame, const TCHAR* Label) -> bool {
				if (ProbeFrame == DownFrame)
					if (!BeginSlateButtonClick(HUD, Label)) { Fail(TEXT("button not found")); return false; }
				if (ProbeFrame == UpFrame) SlateMouseUp(PendingClickPos);
				return true;
			};
			auto Advance = [this, HUD, Save, Commission]() {
				UE_LOG(LogLakeside, Display, TEXT("DeviceMouseQA stage=%d ok page=%d tab=%d shed=%d state=%d balance=%d"),
					ProbeStage, HUD->GetOsPageIndex(), HUD->GetPhoneTabIndex(), int32(HUD->IsShowingShedList()),
					int32(Commission->GetState()), Save->GetBalance());
				++ProbeStage; ProbeFrame = 0; bRequestedShot = false;
				return true;
			};
			auto MaybeShot = [&](const TCHAR* Name) -> bool {
				if (!bRequestedShot) {
					bRequestedShot = true;
					FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
					return true;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				return Advance();
			};

			const int32 S = ProbeStage;
			if (S == 0) {
				if (ProbeFrame == 1) { Save->ResetSaveData(); Reno->ResetAllForPreview(); }
				if (ProbeFrame == 2) {
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation((Dirt->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					SlateTap(EKeys::Two);
				}
				if (ProbeFrame >= 24 && Age - RenoStageAt >= 0.45f) {
					if (HUD->IsDeviceOpen() || Pawn->GetCurrentTool() != ELakesideTool::Mop) return Fail(TEXT("mop slate key"));
					if (!HUD->IsToolPromptVisible() || !HUD->IsContextPromptVisible() || !HUD->IsReticleVisible()) return Fail(TEXT("initial tool or context prompt"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("initial viewport focus"));
					return Advance();
				}
			} else if (S == 1) {
				if (ProbeFrame == 3) SlateTap(EKeys::M);
				if (ProbeFrame >= 20 && Age - RenoStageAt >= 0.3f) {
					if (!HUD->IsDeviceOpen() || HUD->IsDesktopOpen() || HUD->GetPhoneTabIndex() != 0) return Fail(TEXT("phone open via M"));
					if (!PC->bShowMouseCursor || !PC->IsMoveInputIgnored() || !PC->IsLookInputIgnored()) return Fail(TEXT("phone input pairing"));
					if (HUD->IsToolPromptVisible() || HUD->IsContextPromptVisible() || HUD->IsReticleVisible() || HUD->IsQuestTrackerVisible())
						return Fail(TEXT("world prompts not hidden on phone"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("phone focus"));
					return MaybeShot(TEXT("devmouse_01_phone_no_world_prompts"));
				}
			} else if (S == 2) {
				if (!ClickAt(3, 6, TEXT("任务"))) return false;
				if (ProbeFrame == 10 && HUD->GetPhoneTabIndex() != 1) return Fail(TEXT("phone task tab click"));
				if (!ClickAt(12, 15, TEXT("棚屋清单"))) return false;
				if (ProbeFrame >= 32 && Age - RenoStageAt >= 0.35f) {
					if (!HUD->IsShowingShedList() || HUD->GetPhoneTabIndex() != 1) return Fail(TEXT("shed list button click"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("focus after phone buttons"));
					return MaybeShot(TEXT("devmouse_02_phone_shed_list_clicked"));
				}
			} else if (S == 3) {
				if (!ClickAt(3, 6, TEXT("小屋清单"))) return false;
				if (ProbeFrame == 10 && HUD->IsShowingShedList()) return Fail(TEXT("home list button click"));
				if (ProbeFrame == 12) SlateTap(EKeys::Tab);
				if (ProbeFrame == 16) SlateTap(EKeys::Tab);
				if (ProbeFrame >= 24 && Age - RenoStageAt >= 0.3f) {
					if (HUD->GetPhoneTabIndex() != 0) return Fail(TEXT("phone Tab after button clicks"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("focus after phone Tab"));
					return Advance();
				}
			} else if (S == 4) {
				if (ProbeFrame == 3) {
					UGameViewportClient* VP = World->GetGameViewport();
					PendingClickPos = VP->GetGameViewportWidget()->GetCachedGeometry().LocalToAbsolute(FVector2D(18.f, 18.f));
					Dirt->ResetDirtState();
					if (!SlateMouseDown(PendingClickPos)) return Fail(TEXT("backdrop mouse down not handled"));
				}
				if (ProbeFrame == 6) SlateMouseUp(PendingClickPos);
				if (ProbeFrame == 12 && !HUD->IsDeviceOpen()) return Fail(TEXT("backdrop click closed phone"));
				if (ProbeFrame == 14) {
					if (!BeginSlateButtonClick(HUD, TEXT("收起"))) return Fail(TEXT("phone collapse button missing"));
				}
				if (ProbeFrame == 17) SlateMouseUp(PendingClickPos);
				if (ProbeFrame >= 28 && Age - RenoStageAt >= 0.3f) {
					if (HUD->IsDeviceOpen() || PC->bShowMouseCursor || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored())
						return Fail(TEXT("phone close button state"));
					if (!HUD->IsToolPromptVisible() || !HUD->IsContextPromptVisible() || !HUD->IsReticleVisible()) return Fail(TEXT("prompts not restored after phone close"));
					if (Dirt->GetCleanProgress() > 0.f) return Fail(TEXT("backdrop click scrubbed dirt"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("focus after phone close button"));
					return Advance();
				}
			} else if (S == 5) {
				if (ProbeFrame == 2) { MoveStartMouseQA = Pawn->GetActorLocation(); SlateKey(EKeys::D, true); }
				if (ProbeFrame == 12) {
					PC->InputKey(FInputKeyEventArgs(World->GetGameViewport()->Viewport, FInputDeviceId::CreateFromInternalId(0),
						EKeys::MouseX, 3.f, World->GetDeltaSeconds(), 1, FPlatformTime::Cycles64()));
				}
				if (ProbeFrame >= 26 && Age - RenoStageAt >= 0.3f) {
					SlateKey(EKeys::D, false);
					if (FVector::Dist2D(MoveStartMouseQA, Pawn->GetActorLocation()) < 10.f) return Fail(TEXT("movement blocked after click close"));
					Dirt->ResetDirtState();
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation((Dirt->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					return Advance();
				}
			} else if (S == 6) {
				if (ProbeFrame == 2) SlateTap(EKeys::M);
				if (ProbeFrame == 8 && !HUD->IsDeviceOpen()) return Fail(TEXT("phone reopen M"));
				if (!ClickAt(10, 13, TEXT("家具"))) return false;
				if (ProbeFrame == 18 && HUD->GetPhoneTabIndex() != 2) return Fail(TEXT("furniture tab click"));
				if (ProbeFrame == 19) PC->SetControlRotation(FRotator(-5,180,0));
				if (ProbeFrame == 24) SlateTap(EKeys::M);
				if (ProbeFrame >= 34 && Age - RenoStageAt >= 0.4f) {
					if (HUD->IsDeviceOpen() || !HUD->IsToolPromptVisible()) return Fail(TEXT("M close after phone tab click"));
					if (HUD->IsContextPromptVisible()) return Fail(TEXT("context prompt did not follow target change during device"));
					return Advance();
				}
			} else if (S == 7) {
				if (ProbeFrame == 2) {
					Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0,90,0));
				}
				if (ProbeFrame == 6) SlateTap(EKeys::F);
				if (ProbeFrame >= 22 && Age - RenoStageAt >= 0.3f) {
					if (!HUD->IsDesktopOpen() || !PC->bShowMouseCursor || !PC->IsMoveInputIgnored() || !PC->IsLookInputIgnored())
						return Fail(TEXT("desktop open F"));
					if (HUD->IsToolPromptVisible() || HUD->IsContextPromptVisible() || HUD->IsReticleVisible() || HUD->IsQuestTrackerVisible())
						return Fail(TEXT("world prompts not hidden on desktop"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("desktop focus"));
					return MaybeShot(TEXT("devmouse_07_desktop_no_tool_prompt"));
				}
			} else if (S == 8) {
				if (!ClickAt(3, 6, TEXT("委托"))) return false;
				if (ProbeFrame == 10 && HUD->GetOsPageIndex() != 1) return Fail(TEXT("commission nav click"));
				if (ProbeFrame == 12) SlateTap(EKeys::Tab);
				if (ProbeFrame == 16) SlateTap(EKeys::Tab);
				if (ProbeFrame >= 26 && Age - RenoStageAt >= 0.3f) {
					if (HUD->GetOsPageIndex() != 3) return Fail(TEXT("desktop Tab after nav click"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("desktop focus after Tab"));
					return Advance();
				}
			} else if (S == 9) {
				if (!ClickAt(3, 6, TEXT("邮件"))) return false;
				if (ProbeFrame == 10 && HUD->GetOsPageIndex() != 0) return Fail(TEXT("mail nav click"));
				if (ProbeFrame == 12) SlateTap(EKeys::Enter);
				if (ProbeFrame >= 26 && Age - RenoStageAt >= 0.3f) {
					if (Commission->GetState() != ELakesideCommissionState::Accepted) return Fail(TEXT("Enter did not accept after mail click"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("focus after Enter accept"));
					return MaybeShot(TEXT("devmouse_09_mail_enter_after_click"));
				}
			} else if (S == 10) {
				if (!ClickAt(3, 6, TEXT("财务"))) return false;
				if (ProbeFrame == 10 && HUD->GetOsPageIndex() != 3) return Fail(TEXT("finance nav click"));
				if (ProbeFrame == 12) SlateTap(EKeys::Enter);
				if (ProbeFrame >= 24 && Age - RenoStageAt >= 0.3f) {
					if (Commission->GetState() != ELakesideCommissionState::Accepted || Save->GetBalance() != 160)
						return Fail(TEXT("finance Enter delivered commission"));
					return Advance();
				}
			} else if (S == 11) {
				if (!ClickAt(3, 6, TEXT("委托"))) return false;
				if (ProbeFrame == 10 && HUD->GetOsPageIndex() != 1) return Fail(TEXT("commission nav second click"));
				if (ProbeFrame == 12) SlateTap(EKeys::F);
				if (ProbeFrame >= 24 && Age - RenoStageAt >= 0.3f) {
					if (HUD->IsDeviceOpen() || PC->bShowMouseCursor || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored())
						return Fail(TEXT("F close after nav click"));
					return Advance();
				}
			} else if (S == 12) {
				if (ProbeFrame == 2) SlateTap(EKeys::F);
				if (ProbeFrame == 8 && !HUD->IsDesktopOpen()) return Fail(TEXT("desktop reopen F"));
				if (!ClickAt(10, 13, TEXT("关闭"))) return false;
				if (ProbeFrame == 20) {
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0,0,0));
					MoveStartMouseQA = Pawn->GetActorLocation();
					SlateKey(EKeys::D, true);
				}
				if (ProbeFrame >= 38 && Age - RenoStageAt >= 0.35f) {
					SlateKey(EKeys::D, false);
					if (HUD->IsDeviceOpen() || PC->IsMoveInputIgnored()) return Fail(TEXT("desktop close button"));
					if (FVector::Dist2D(MoveStartMouseQA, Pawn->GetActorLocation()) < 10.f) return Fail(TEXT("movement blocked after close button"));
					Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
					return Advance();
				}
			} else if (S == 13) {
				if (ProbeFrame == 2) SlateTap(EKeys::F);
				if (ProbeFrame == 6 && !HUD->IsDesktopOpen()) return Fail(TEXT("desktop not open before shop click"));
				if (!ClickAt(8, 11, TEXT("家居商城"))) return false;
				if (ProbeFrame == 16 && HUD->GetOsPageIndex() != 2) return Fail(TEXT("shop nav click"));
				if (ProbeFrame == 18) SlateTap(EKeys::Escape);
				if (ProbeFrame >= 28 && Age - RenoStageAt >= 0.3f) {
					if (HUD->IsDeviceOpen() || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored()) return Fail(TEXT("Esc close after shop click"));
					if (!FocusOnGameViewport(World)) return Fail(TEXT("focus after Esc close"));
					return Advance();
				}
			} else if (S == 14) {
				if (ProbeFrame == 2) {
					Pawn->SetActorLocation(FVector(-675,-120,124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation((Dirt->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					Dirt->ResetDirtState();
					SlateTap(EKeys::Two);
				}
				if (ProbeFrame == 8) PC->InputKey(FInputKeyEventArgs(World->GetGameViewport()->Viewport, FInputDeviceId::CreateFromInternalId(0),
					EKeys::LeftMouseButton, IE_Pressed, FPlatformTime::Cycles64()));
				if (ProbeFrame >= 28 && Age - RenoStageAt >= 0.45f) {
					PC->InputKey(FInputKeyEventArgs(World->GetGameViewport()->Viewport, FInputDeviceId::CreateFromInternalId(0),
						EKeys::LeftMouseButton, IE_Released, FPlatformTime::Cycles64()));
					if (Dirt->GetCleanProgress() <= 0.f) return Fail(TEXT("scrub did not resume after devices"));
					if (!HUD->IsToolPromptVisible() || HUD->IsDeviceOpen()) return Fail(TEXT("HUD not restored before final shot"));
					return MaybeShot(TEXT("devmouse_14_scrub_after_devices"));
				}
			} else if (S == 15) {
				if (Age >= 24.f || HUD->IsArrivalCallRinging()) return Fail(TEXT("arrival call interfered with test"));
				UE_LOG(LogLakeside, Display, TEXT("DeviceMouseQA completed age=%.2f"), Age);
				FPlatformMisc::RequestExit(false, TEXT("DeviceMouseQA.Done"));
				return false;
			}

			if (ProbeFrame >= 90) return Fail(TEXT("stage timed out"));
			return true;
		}

		TWeakObjectPtr<AStaticMeshActor> FurnitureObstacle;

		bool TickGuideShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto Fail = [this]() {
				UE_LOG(LogLakeside, Error, TEXT("GuideQA failed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("GuideQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission) return Fail();
			auto Input = [PC](FKey Key) {
				for (EInputEvent Event : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), Key, Event, FPlatformTime::Cycles64()));
			};
			// Let the real delayed call time out before checking arrival-dependent tracker UI.
			if (Age < 44.f)
			{
				Pawn->SetActorLocation(FVector(240,20,124), false, nullptr, ETeleportType::TeleportPhysics);
				return true;
			}
			if (ProbeStage == 10)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("GuideQA completed commission states and live progress"));
				FPlatformMisc::RequestExit(false, TEXT("GuideQA.Done")); return false;
			}
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (ProbeStage == 0) { Save->ResetSaveData(); Reno->ResetAllForPreview(); Input(EKeys::M); }
				if (ProbeStage == 1) { Input(EKeys::M); Input(EKeys::F); HUD->SetOsPage(0); Input(EKeys::Enter); Input(EKeys::Tab); }
				if (ProbeStage == 2)
				{
					// Canonical actor fixtures isolate guide refresh from previously tested tool mechanics.
					for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M2_Dirt_Shed"))) It->SetCleanedInstant(true);
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) It->SetRepairedInstant(false);
				}
				if (ProbeStage == 3) { Input(EKeys::F); Input(EKeys::M); }
				if (ProbeStage == 4) Input(EKeys::M);
				if (ProbeStage == 5) { Input(EKeys::F); }
				if (ProbeStage == 6) { HUD->SetOsPage(0); Input(EKeys::Enter); Input(EKeys::Tab); }
				if (ProbeStage == 7) { Input(EKeys::F); Input(EKeys::M); }
				if (ProbeStage == 8) Input(EKeys::M);
				if (ProbeStage == 9)
				{
					Reno->CompleteAllForPreview();
					for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) It->SetClearedInstant();
					for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) { It->MarkInstalled(nullptr, true); Reno->NotifyCarryInstalled(*It); }
					Input(EKeys::M);
				}
			}
			// InputKey is consumed on the next player-input frame; select pages after opening.
			if (ProbeFrame == 3)
			{
				if (ProbeStage == 0 || ProbeStage == 3 || ProbeStage == 7 || ProbeStage == 9)
				{ HUD->SetPhoneTab(1); HUD->SetShowShed(ProbeStage == 3); }
				if (ProbeStage == 5) HUD->SetOsPage(1);
			}
			if (Age - RenoStageAt < 1.2f) return true;
			const auto ExpectedState = ProbeStage == 0 ? ELakesideCommissionState::NotAccepted :
				ProbeStage < 6 ? ELakesideCommissionState::Accepted : ELakesideCommissionState::Delivered;
			if (Commission->GetState() != ExpectedState || Reno->GetHomeRemainingCount() != (ProbeStage == 9 ? 0 : 11) ||
				Reno->GetShedRemainingCount() != (ProbeStage < 2 ? 2 : 0)) return Fail();
			const bool bDesktop = ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 5 || ProbeStage == 6;
			const bool bPhone = ProbeStage == 0 || ProbeStage == 3 || ProbeStage == 7 || ProbeStage == 9;
			if (HUD->IsDesktopOpen() != bDesktop || HUD->IsDeviceOpen() != (bDesktop || bPhone)) return Fail();
			if ((bPhone && HUD->GetPhoneTabIndex() != 1) || (bDesktop && HUD->GetOsPageIndex() != 1)) return Fail();
			const FString Expected = ProbeStage == 0 ? TEXT("去书房电脑看老顾的委托邮件") :
				ProbeStage == 1 ? TEXT("去湖边栈桥收拾棚屋，还剩 2 件") :
				ProbeStage < 6 ? (bDesktop ? TEXT("棚屋已修好，去邮件页交房领工钱") : TEXT("棚屋已修好，回书房电脑交房领工钱")) :
				// Wave 1: after the shed delivery the pier job is the next action.
				(bDesktop ? TEXT("去邮件页接老顾的栈桥照明委托") : TEXT("去书房电脑接老顾的新委托"));
			if (HUD->GetCommissionNextAction(bDesktop) != Expected) return Fail();
			UE_LOG(LogLakeside, Display, TEXT("GuideQA stage=%d home=%d shed=%d hint=%s"), ProbeStage,
				Reno->GetHomeRemainingCount(), Reno->GetShedRemainingCount(), *Expected);
			if (ProbeStage != 4 && ProbeStage != 5 && ProbeStage != 6)
				FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("guide_%02d"), ProbeStage), true, false);
			++ProbeStage; ProbeFrame = 0; return true;
		}

		bool TickFurnitureShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (ProbeStage == 24 || ProbeStage == 33)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("FurnitureQA completed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("FurnitureQA.Done")); return false;
			}
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Place = Pawn->GetPlacementComponent();
			auto Fail = [this]()
			{
				UE_LOG(LogLakeside, Error, TEXT("FurnitureQA failed stage=%d frame=%d"), ProbeStage, ProbeFrame);
				FPlatformMisc::RequestExit(false, TEXT("FurnitureQA.Failed")); return false;
			};
			if (!Save || !Place) return Fail();
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Input = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (ProbeStage == 0) Save->ResetSaveData();
				if (ProbeStage == 0 || ProbeStage == 21)
					Pawn->SetActorLocation(FVector(-570,-200,124), false, nullptr, ETeleportType::TeleportPhysics);
				if (ProbeStage == 1 || ProbeStage == 22 || ProbeStage == 30)
					Pawn->SetActorLocation(FVector(-570,100,124), false, nullptr, ETeleportType::TeleportPhysics);
				if (ProbeStage == 9) { Input(EKeys::Five); Save->SetBalance(1000); }
				if (ProbeStage == 18)
				{
					// Offset fixture leaves the centre floor ray clear but blocks the footprint.
					auto* Obstacle = World->SpawnActor<AStaticMeshActor>(FVector(-535,350,66), FRotator::ZeroRotator);
					if (!Obstacle) return Fail();
					auto* Mesh = Obstacle->GetStaticMeshComponent();
					Mesh->SetMobility(EComponentMobility::Movable);
					Mesh->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cube.Cube")));
					Obstacle->SetActorScale3D(FVector(.2,.5,.6));
					Mesh->SetCollisionProfileName(TEXT("BlockAll"));
					FurnitureObstacle = Obstacle;
				}
				if (ProbeStage == 19 && FurnitureObstacle.IsValid()) FurnitureObstacle->Destroy();
			}
			if (ProbeFrame == 4)
			{
				if (ProbeStage == 0 || ProbeStage == 21)
					PC->SetControlRotation((FVector(-570,-420,36)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (ProbeStage == 1 || ProbeStage == 22 || ProbeStage == 30)
					PC->SetControlRotation((FVector(-570,350,36)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (ProbeStage == 19)
					PC->SetControlRotation((FVector(-715,350,36)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (ProbeStage == 20)
				{
					// Clear the eaves and trees before exercising an empty ray.
					Pawn->SetActorLocation(FVector(100000,100000,10000), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(80,90,0));
				}
				if (ProbeStage == 0 || ProbeStage == 10) Input(EKeys::Five);
				if (ProbeStage == 2) Input(EKeys::R);
				if (ProbeStage == 3) Key(EKeys::LeftShift, IE_Pressed);
				if (ProbeStage == 8 || ProbeStage == 12 || ProbeStage == 14 || ProbeStage == 16) Input(EKeys::Tab);
				// Wave 1 catalog grew to ten items: six Tabs wrap the selection
				// from the lounge chair (index 4) back to the round stool.
				if (ProbeStage == 23) for (int32 TabIndex = 0; TabIndex < 6; ++TabIndex) Input(EKeys::Tab);
				if (ProbeStage == 6 || ProbeStage == 7 || ProbeStage == 13 || ProbeStage == 15 || ProbeStage == 17 || ProbeStage == 31 || ProbeStage == 32) Input(EKeys::Z);
				if (ProbeStage == 11) Input(EKeys::X);
			}
			if (ProbeStage == 3 && ProbeFrame == 7) Input(EKeys::R);
			if (ProbeStage == 3 && ProbeFrame == 9) Key(EKeys::LeftShift, IE_Released);
			if (ProbeFrame == 12 && (ProbeStage == 0 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 8 || ProbeStage == 10 || ProbeStage == 12 || ProbeStage == 14 || ProbeStage == 16 || (ProbeStage >= 18 && ProbeStage <= 21) || ProbeStage == 23)) Input(EKeys::LeftMouseButton);
			if (Age - RenoStageAt < 1.f || ProbeFrame < 15) return true;
			const TCHAR* ExpectedHint = nullptr;
			if (ProbeStage == 0 || ProbeStage == 21) ExpectedHint = TEXT("这件家具要放在地面上");
			if (ProbeStage == 1 || ProbeStage == 22) ExpectedHint = TEXT("点击左键购买并摆放");
			if (ProbeStage == 8) ExpectedHint = TEXT("余额不足，按 Tab 换一件家具");
			if (ProbeStage == 18) ExpectedHint = TEXT("这里有东西挡着，换个位置");
			if (ProbeStage == 19) ExpectedHint = TEXT("边缘没托住，往里挪一点");
			if (ProbeStage == 20) ExpectedHint = TEXT("对准附近的地面");
			if (ExpectedHint && Place->GetPlacementHint().ToString() != ExpectedHint) return Fail();

			UStaticMeshComponent* Preview = nullptr;
			for (TActorIterator<AActor> It(World); It; ++It)
			{
				auto* Mesh = It->FindComponentByClass<UStaticMeshComponent>();
				if (Mesh && Mesh->GetName() == TEXT("PlacementPreviewMesh")) Preview = Mesh;
			}
			if (Preview)
			{
				auto* MID = Cast<UMaterialInstanceDynamic>(Preview->GetMaterial(0));
				const FLinearColor Color = MID ? MID->K2_GetVectorParameterValue(TEXT("Color")) : FLinearColor::Black;
				UE_LOG(LogLakeside, Display, TEXT("FurnitureQA preview stage=%d hidden=%d mesh=%s location=%s yaw=%.1f color=%s hint=%s"),
					ProbeStage, Preview->GetOwner()->IsHidden(), *GetNameSafe(Preview->GetStaticMesh()), *Preview->GetComponentLocation().ToString(), Preview->GetComponentRotation().Yaw, *Color.ToString(), *Place->GetPlacementHint().ToString());
				if (ProbeStage == 2 && !FMath::IsNearlyEqual(Preview->GetComponentRotation().Yaw,45.,.1)) return Fail();
				if (ProbeStage == 3 && !FMath::IsNearlyEqual(Preview->GetComponentRotation().Yaw,60.,.1)) return Fail();
				if ((ProbeStage == 1 || ProbeStage == 22) && Color.G <= Color.R) return Fail();
				if ((ProbeStage == 0 || ProbeStage == 8 || ProbeStage == 18 || ProbeStage == 19 || ProbeStage == 21) && Color.R <= Color.G) return Fail();
				if (ProbeStage == 20 && !Preview->GetOwner()->IsHidden()) return Fail();
			}
			else if (ProbeStage < 24 && ProbeStage != 9) return Fail();
			int32 ExpectedCount = 0, ExpectedBalance = ProbeStage < 9 ? 160 : 1000;
			if (ProbeStage == 4 || ProbeStage == 5) { ExpectedCount=1; ExpectedBalance=0; }
			if (ProbeStage == 10) { ExpectedCount=1; ExpectedBalance=760; }
			if (ProbeStage == 12) { ExpectedCount=1; ExpectedBalance=680; }
			if (ProbeStage == 14) { ExpectedCount=1; ExpectedBalance=520; }
			if (ProbeStage == 16) { ExpectedCount=1; ExpectedBalance=320; }
			if (ProbeStage == 23 || ProbeStage == 30) { ExpectedCount=1; ExpectedBalance=840; }
			UE_LOG(LogLakeside, Display, TEXT("FurnitureQA stage=%d count=%d balance=%d records=%d"),
				ProbeStage, Place->GetPlacedCount(), Save->GetBalance(), Save->GetFurnitureRecords().Num());
			if (Place->GetPlacedCount()!=ExpectedCount || Save->GetBalance()!=ExpectedBalance || Save->GetFurnitureRecords().Num()!=ExpectedCount) return Fail();
			for (TActorIterator<ALakesidePlacedFurnitureActor> It(World); It; ++It)
			{
				auto* Mesh = It->FindComponentByClass<UStaticMeshComponent>();
				if (!Mesh || !FMath::IsNearlyEqual(Mesh->Bounds.Origin.Z-Mesh->Bounds.BoxExtent.Z,36.,.2) || It->IsActorTickEnabled()) return Fail();
				UE_LOG(LogLakeside, Display, TEXT("FurnitureQA placed stage=%d id=%s price=%d location=%s yaw=%.1f bottom=%.2f"), ProbeStage, *It->GetFurnitureId().ToString(), It->GetPaidPrice(), *It->GetActorLocation().ToString(), It->GetActorRotation().Yaw, Mesh->Bounds.Origin.Z-Mesh->Bounds.BoxExtent.Z);
				if (ProbeStage == 30 && (It->GetFurnitureId()!=FName(TEXT("Stool_Round")) || It->GetPaidPrice()!=160 || !It->GetActorLocation().Equals(FVector(-575,350,36),.2) || !FMath::IsNearlyEqual(It->GetActorRotation().Yaw,60.,.1))) return Fail();
			}
			if (ProbeStage == 9 && (Place->IsPlacementActive() || Preview)) return Fail();
			if (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 8 || ProbeStage == 18 || ProbeStage == 19 || ProbeStage == 20 || ProbeStage == 23 || ProbeStage == 30) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame = 0; ++ProbeStage;
			return true;
		}
		TWeakObjectPtr<AStaticMeshActor> CarryObstacle;
		bool bCarryBounceSampled = false;
		bool bCarrySlideSampled = false;
		bool bCarryLandedSampled = false;
		bool bCarryInstallSent = false;
		bool bCarrySlideResetDone = false;
		bool bCarrySilentInterruptDone = false;
		bool bCarryDropSent = false;
		float CarryActionAt = 0.0f;
		FVector CarryFrom = FVector::ZeroVector;
		FVector CarryTo = FVector::ZeroVector;
		bool bCarryHearthShot = false;
		bool bCarryHearthDegraded = false;
		int32 CarryHearthSamples = 0;
		double CarryHearthMinGap = 1e9;

		bool TickCarryShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (ProbeStage == 23)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("CarryQA completed pickup blocked drop tool install reset reload bounce slide silent interrupt hearthnear"));
				FPlatformMisc::RequestExit(false, TEXT("CarryQA.Done")); return false;
			}
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesideCarryItemActor* Item = nullptr;
			ALakesideInstallSlotActor* Slot = nullptr;
			for (TActorIterator<ALakesideCarryItemActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Carry_Firewood"))) Item = *It;
			for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_CarrySlot_Firewood"))) Slot = *It;
			auto Fail = [this]()
			{
				UE_LOG(LogLakeside, Error, TEXT("CarryQA failed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("CarryQA.Failed")); return false;
			};
			// Issue a screenshot only when none is pending, so merged requests
			// are never counted as distinct captures; log every issued shot.
			auto RequestShot = [](const TCHAR* Tag)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return false;
				FScreenshotRequest::RequestScreenshot(true);
				UE_LOG(LogLakeside, Display, TEXT("CarryQA shot %s"), Tag);
				return true;
			};
			auto CarryResetClean = [](ALakesideCarryItemActor* It, ALakesideInstallSlotActor* Sl)
			{
				return !It->IsInstalled() && !It->IsCarried() && !It->IsInstallSliding() && !It->IsActorTickEnabled()
					&& !Sl->IsOccupied() && !Sl->HasLandedNotified()
					&& It->GetActorLocation().Equals(FVector(20,285,36), 0.1)
					&& It->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)
					&& It->GetItemMeshCollisionEnabled() == ECollisionEnabled::QueryAndPhysics
					&& Sl->IsGuidePadVisible() && Sl->GetGuidePadCollisionEnabled() == ECollisionEnabled::QueryOnly;
			};
			if (!Save || !Reno || !Item || !Slot) return Fail();
			auto Input = [PC](FKey Key)
			{
				for (EInputEvent Event : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), Key, Event, FPlatformTime::Cycles64()));
			};
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (ProbeStage == 0)
				{
					Save->ResetSaveData(); Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(20, 147, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
				}
				if (ProbeStage == 2)
				{
					// A narrow raised surface catches the old centre-only floor trace.
					auto* Obstacle = World->SpawnActor<AStaticMeshActor>(FVector(20,252,66), FRotator::ZeroRotator);
					if (!Obstacle) return Fail();
					Obstacle->GetStaticMeshComponent()->SetMobility(EComponentMobility::Movable);
					Obstacle->GetStaticMeshComponent()->SetStaticMesh(LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube")));
					Obstacle->SetActorScale3D(FVector(0.10,0.10,0.60));
					Obstacle->GetStaticMeshComponent()->SetCollisionProfileName(TEXT("BlockAll"));
					CarryObstacle = Obstacle;
					PC->SetControlRotation(FRotator(10,90,0));
				}
				if (ProbeStage == 4)
				{
					if (CarryObstacle.IsValid()) CarryObstacle->Destroy();
					PC->SetControlRotation(FRotator(10,90,0));
				}
				if (ProbeStage == 6)
					Pawn->SetActorLocation(FVector(-22,-390,124), false, nullptr, ETeleportType::TeleportPhysics);
				if (ProbeStage == 7) Reno->ResetAllForPreview();
				if (ProbeStage == 8)
				{
					if (!Save->LoadFromDisk()) return Fail();
					Reno->RegisterCarrySlot(Slot);
				}
				if (ProbeStage == 9)
				{
					Slot->ResetSlotState();
					Pawn->SetActorLocation(FVector(20,147,124), false, nullptr, ETeleportType::TeleportPhysics);
					Item->PickUp(Pawn);
					Item->PutDown(FVector(100000,100000,10000), FRotator::ZeroRotator);
				}
				if (ProbeStage == 10 || ProbeStage == 11)
				{
					if (CarryObstacle.IsValid()) CarryObstacle->Destroy();
					const FVector Pos = ProbeStage == 10 ? FVector(39,252,66) : FVector(20,207,170);
					auto* Obstacle = World->SpawnActor<AStaticMeshActor>(Pos, FRotator::ZeroRotator);
					if (!Obstacle) return Fail();
					auto* Mesh = Obstacle->GetStaticMeshComponent();
					Mesh->SetMobility(EComponentMobility::Movable);
					Mesh->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cube.Cube")));
					Obstacle->SetActorScale3D(ProbeStage == 10 ? FVector(.1,.8,.6) : FVector(1,.1,2.68));
					Mesh->SetCollisionProfileName(TEXT("BlockAll"));
					CarryObstacle = Obstacle;
					PC->SetControlRotation(FRotator(10,90,0));
				}
				if (ProbeStage == 12)
				{
					if (CarryObstacle.IsValid()) CarryObstacle->Destroy();
					FActorSpawnParameters Params;
					Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
					auto* TemporaryCarrier = World->SpawnActor<ALakesideCharacter>(FVector(100000,100000,10000),FRotator::ZeroRotator,Params);
					if (!TemporaryCarrier) return Fail();
					// Detach from the actual player before testing loss of a temporary carrier.
					Item->ResetCarryState(); Item->PickUp(TemporaryCarrier); TemporaryCarrier->Destroy();
				}
				if (ProbeStage == 13 || ProbeStage == 15 || ProbeStage == 17 || ProbeStage == 19)
				{
					if (ProbeStage == 17 || ProbeStage == 19) Slot->ResetSlotState();
					Pawn->SetActorLocation(FVector(20,147,124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
				}
				if (ProbeStage == 14)
				{
					bCarryBounceSampled = false;
					bCarryDropSent = false;
					PC->SetControlRotation(FRotator(10,90,0));
				}
				if (ProbeStage == 16 || ProbeStage == 18 || ProbeStage == 20)
				{
					bCarryInstallSent = false;
					bCarrySlideSampled = false;
					bCarryLandedSampled = false;
					bCarrySlideResetDone = false;
					bCarrySilentInterruptDone = false;
					Pawn->SetActorLocation(FVector(-22,-390,124), false, nullptr, ETeleportType::TeleportPhysics);
				}
				if (ProbeStage == 22)
				{
					// Northwest close approach: from south of the sofa the carried
					// rack centre lands west of the slab east face (X=-65) while
					// still above its top (Z=50), so the slide must clear the
					// slab footprint before descending below the top.
					bCarryInstallSent = false;
					bCarryHearthShot = false;
					bCarryHearthDegraded = false;
					CarryHearthSamples = 0;
					CarryHearthMinGap = 1e9;
					Slot->ResetSlotState();
					Pawn->SetActorLocation(FVector(-110, -450, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
					Item->PickUp(Pawn);
				}
				if (ProbeStage == 21)
				{
					Slot->ResetSlotState();
					Item->SnapInstallToSlot(Slot, true);
					if (!Item->IsInstalled() || Item->IsInstallSliding() || Item->IsActorTickEnabled() || Slot->HasLandedNotified()
						|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)
						|| Item->GetItemMeshCollisionEnabled() != ECollisionEnabled::QueryAndPhysics
						|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)) return Fail();
				}
				if (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 5 || ProbeStage == 13 || ProbeStage == 15 || ProbeStage == 17 || ProbeStage == 19)
					PC->SetControlRotation((Item->GetActorLocation() + FVector(0,0,25) - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if ((ProbeStage >= 6 && ProbeStage <= 8) || ProbeStage == 16 || ProbeStage == 18 || ProbeStage == 20 || ProbeStage == 22)
					PC->SetControlRotation((Slot->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			}
			if (ProbeFrame == 3)
			{
				if (ProbeStage == 2)
				{
					FHitResult Hit;
					FCollisionQueryParams Params;
					Params.AddIgnoredActor(Pawn); Params.AddIgnoredActor(Item);
					if (!World->LineTraceSingleByChannel(Hit,FVector(20,252,150),FVector(20,252,35),ECC_Visibility,Params)
						|| Hit.GetActor() != CarryObstacle.Get()) return Fail();
				}
				if (ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 6 || ProbeStage == 10 || ProbeStage == 11
					|| ProbeStage == 13 || ProbeStage == 14 || ProbeStage == 15 || ProbeStage == 17 || ProbeStage == 19) Input(EKeys::E);
				if (ProbeStage == 14) { CarryActionAt = Age; bCarryDropSent = true; }
				if (ProbeStage == 3) Input(EKeys::Two);
			}
			// Early sampling inside the short bounce/slide windows (before the 0.8s gate).
			// Poll instead of failing on the first frame: a hitch/tick-order frame
			// near a window edge keeps polling, with a logged fallback only after
			// the whole window has passed (still requiring the end-state proofs).
			if (ProbeStage == 14 && bCarryDropSent && !bCarryBounceSampled && Age - CarryActionAt >= 0.07f)
			{
				const FVector Pivot = Item->GetVisualPivotRelativeScale();
				if (!Pivot.Equals(FVector::OneVector, 0.01))
				{
					UE_LOG(LogLakeside, Display, TEXT("CarryQA bounce sampled pivot=%s location=%s"), *Pivot.ToString(), *Item->GetActorLocation().ToString());
					bCarryBounceSampled = true;
					PC->SetControlRotation((Item->GetActorLocation() + FVector(0,0,20) - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					FScreenshotRequest::RequestScreenshot(true);
				}
				else if (Age - CarryActionAt >= 0.32f) return Fail();
			}
			if ((ProbeStage == 16 || ProbeStage == 18 || ProbeStage == 20 || ProbeStage == 22) && !bCarryInstallSent && Age - RenoStageAt >= 0.45f)
			{
				CarryFrom = Item->GetActorLocation();
				CarryTo = Slot->GetActorLocation();
				CarryActionAt = Age;
				bCarryInstallSent = true;
				if (ProbeStage == 22)
				{
					// The fixture must start with the footprint west of the slab
					// east face while still above the slab top, otherwise the
					// descent clearance checks below prove nothing.
					const float YawRad = FMath::DegreesToRadians(Item->GetActorRotation().Yaw);
					const float CosY = FMath::Cos(YawRad);
					const float SinY = FMath::Sin(YawRad);
					double StartMinX = 1e9;
					for (double SX : {-33.0, 33.0})
						for (double SY : {-18.0, 18.0})
							StartMinX = FMath::Min(StartMinX, CarryFrom.X + SX * CosY - SY * SinY);
					UE_LOG(LogLakeside, Display, TEXT("CarryQA hearthnear startoverlap minx=%.1f bottom=%.1f"), StartMinX, CarryFrom.Z);
					if (StartMinX >= -65.0 || CarryFrom.Z <= 50.0) return Fail();
				}
				Input(EKeys::E);
				UE_LOG(LogLakeside, Display, TEXT("CarryQA install sent stage=%d from=%s to=%s"), ProbeStage, *CarryFrom.ToString(), *CarryTo.ToString());
			}
			if (ProbeStage == 16 && bCarryInstallSent && !bCarrySlideSampled && Age - CarryActionAt >= 0.08f)
			{
				const float Elapsed = Age - CarryActionAt;
				if (Item->IsInstallSliding())
				{
					const FVector Loc = Item->GetActorLocation();
					const double Dist = (CarryTo - CarryFrom).Size();
					const double Alpha = Dist > 1.0 ? FVector::DotProduct(Loc - CarryFrom, CarryTo - CarryFrom) / (Dist * Dist) : -1.0;
					if (Dist >= 20.0 && Alpha >= 0.08 && Alpha <= 0.98)
					{
						const FName SlotSaveLabel(*Slot->GetActorNameOrLabel());
						const bool bSaveLabel = Save->GetCompletedTargets().Contains(SlotSaveLabel);
						const int32 CarryCount = Reno->GetStats().CarryInstalled;
						UE_LOG(LogLakeside, Display, TEXT("CarryQA slide sampled alpha=%.3f dist=%.1f pivot=%s location=%s occupied=%d savelabel=%d stats=%d"), Alpha, Dist, *Item->GetVisualPivotRelativeScale().ToString(), *Loc.ToString(), Slot->IsOccupied() ? 1 : 0, bSaveLabel ? 1 : 0, CarryCount);
						if (!Slot->IsOccupied() || !bSaveLabel || CarryCount < 1) return Fail();
						bCarrySlideSampled = true;
						FScreenshotRequest::RequestScreenshot(true);
					}
					else if (Elapsed >= 0.35f) return Fail();
				}
				else if (Elapsed >= 0.50f)
				{
					// Hitch skipped the whole slide between QA ticks: accept only
					// with the committed end-state proofs, and say so in the log.
					const FName SlotSaveLabel(*Slot->GetActorNameOrLabel());
					if (!Item->IsInstalled() || !Slot->IsOccupied() || !Save->GetCompletedTargets().Contains(SlotSaveLabel)
						|| Reno->GetStats().CarryInstalled < 1
						|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)) return Fail();
					UE_LOG(LogLakeside, Display, TEXT("CarryQA slide hitch-tolerant sampled location=%s"), *Item->GetActorLocation().ToString());
					bCarrySlideSampled = true;
				}
			}
			if (ProbeStage == 16 && bCarryInstallSent && bCarrySlideSampled && !bCarryLandedSampled && Age - CarryActionAt >= 0.35f)
			{
				if (!Item->IsInstallSliding())
				{
					const FVector Pivot = Item->GetVisualPivotRelativeScale();
					if (!Pivot.Equals(FVector::OneVector, 0.01))
					{
						UE_LOG(LogLakeside, Display, TEXT("CarryQA landed sampled pivot=%s location=%s"), *Pivot.ToString(), *Item->GetActorLocation().ToString());
						bCarryLandedSampled = true;
						FScreenshotRequest::RequestScreenshot(true);
					}
					else if (Age - CarryActionAt >= 0.62f)
					{
						if (!Item->IsInstalled() || !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)) return Fail();
						UE_LOG(LogLakeside, Display, TEXT("CarryQA landed hitch-tolerant sampled location=%s"), *Item->GetActorLocation().ToString());
						bCarryLandedSampled = true;
					}
				}
			}
			if (ProbeStage == 18 && bCarryInstallSent && !bCarrySlideResetDone && Age - CarryActionAt >= 0.08f)
			{
				const bool bHitchLanded = !Item->IsInstallSliding() && Age - CarryActionAt >= 0.40f && Item->IsInstalled();
				if (Item->IsInstallSliding() || bHitchLanded)
				{
					UE_LOG(LogLakeside, Display, TEXT("CarryQA slide reset sampled hitch=%d location=%s"), bHitchLanded ? 1 : 0, *Item->GetActorLocation().ToString());
					Slot->ResetSlotState();
					if (!CarryResetClean(Item, Slot) || Pawn->GetCarriedItem()) return Fail();
					bCarrySlideResetDone = true;
				}
				else if (Age - CarryActionAt >= 0.40f) return Fail();
			}
			if (ProbeStage == 20 && bCarryInstallSent && !bCarrySilentInterruptDone && Age - CarryActionAt >= 0.08f)
			{
				if (Item->IsInstallSliding())
				{
					UE_LOG(LogLakeside, Display, TEXT("CarryQA silent interrupt sampled location=%s"), *Item->GetActorLocation().ToString());
					Item->SnapInstallToSlot(Slot, true);
					if (!Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding() || Item->IsActorTickEnabled()
						|| !Slot->IsOccupied() || Slot->HasLandedNotified() || Slot->IsGuidePadVisible()
						|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)
						|| Item->GetItemMeshCollisionEnabled() != ECollisionEnabled::QueryAndPhysics
						|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)) return Fail();
					bCarrySilentInterruptDone = true;
				}
				else if (Age - CarryActionAt >= 0.40f) return Fail();
			}
			if (ProbeStage == 22 && bCarryInstallSent && Item->IsInstallSliding())
			{
				// Hearth slab envelope from the build script: X[-305,-65] Y[-586,-504] top Z=50.
				// Rack visual footprint is 66x36 cm (half extents 33x18) with its base at actor Z.
				const float Elapsed = Age - CarryActionAt;
				const FVector Loc = Item->GetActorLocation();
				const float YawRad = FMath::DegreesToRadians(Item->GetActorRotation().Yaw);
				const float CosY = FMath::Cos(YawRad);
				const float SinY = FMath::Sin(YawRad);
				double MinX = 1e9, MaxX = -1e9, MinY = 1e9, MaxY = -1e9;
				for (double SX : {-33.0, 33.0})
					for (double SY : {-18.0, 18.0})
					{
						const double CX = Loc.X + SX * CosY - SY * SinY;
						const double CY = Loc.Y + SX * SinY + SY * CosY;
						MinX = FMath::Min(MinX, CX); MaxX = FMath::Max(MaxX, CX);
						MinY = FMath::Min(MinY, CY); MaxY = FMath::Max(MaxY, CY);
					}
				const double Gap = MinX + 65.0;
				if (Loc.Z < 35.9 || Loc.Z > FMath::Max(CarryFrom.Z, CarryTo.Z) + 6.0) return Fail();
				// Below the slab top the footprint AABB must not intersect the
				// slab envelope; while Y overlaps the slab, X gap must stay > 0.
				if (Loc.Z < 50.0 && MinX < -65.0 && MaxX > -305.0 && MinY < -504.0 && MaxY > -586.0) return Fail();
				if (Loc.Z < 50.0 && MinY < -504.0 && MaxY > -586.0)
				{
					CarryHearthMinGap = FMath::Min(CarryHearthMinGap, Gap);
					if (Gap <= 0.0) return Fail();
				}
				++CarryHearthSamples;
				UE_LOG(LogLakeside, Display, TEXT("CarryQA hearthnear sampled t=%.3f loc=%s yaw=%.1f minx=%.1f gap=%.1f miny=%.1f maxy=%.1f bottom=%.1f"), Elapsed, *Loc.ToString(), Item->GetActorRotation().Yaw, MinX, Gap, MinY, MaxY, Loc.Z);
				if (!bCarryHearthShot && Elapsed >= 0.08f) bCarryHearthShot = RequestShot(TEXT("hearthmid"));
				if (Elapsed > 0.6f) return Fail();
			}
			if (ProbeStage == 22 && bCarryInstallSent && !Item->IsInstallSliding() && !bCarryHearthDegraded
				&& !(CarryHearthSamples >= 2 && bCarryHearthShot) && Age - CarryActionAt >= 0.45f)
			{
				// Same hitch tolerance as stage 16: accept only with end-state proofs.
				if (!Item->IsInstalled() || !Slot->IsOccupied() || !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)) return Fail();
				UE_LOG(LogLakeside, Display, TEXT("CarryQA hearthnear hitch-tolerant sampled location=%s"), *Item->GetActorLocation().ToString());
				bCarryHearthDegraded = true;
			}
			if (Age - RenoStageAt < (ProbeStage == 16 || ProbeStage == 18 || ProbeStage == 20 || ProbeStage == 22 ? 1.3f : 0.8f)) return true;
			UE_LOG(LogLakeside, Display, TEXT("CarryQA stage=%d carried=%d installed=%d tool=%d location=%s pivot=%s sliding=%d"),
				ProbeStage, Item->IsCarried(), Item->IsInstalled(), int32(Pawn->GetCurrentTool()), *Item->GetActorLocation().ToString(),
				*Item->GetVisualPivotRelativeScale().ToString(), Item->IsInstallSliding() ? 1 : 0);
			if (ProbeStage == 0 || ProbeStage == 2 || ProbeStage == 6 || ProbeStage == 8 || ProbeStage == 21) FScreenshotRequest::RequestScreenshot(true);
			if (ProbeStage == 22) RequestShot(TEXT("hearthland"));
			if ((ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 3 || ProbeStage == 5 || (ProbeStage >= 9 && ProbeStage <= 11)
				|| ProbeStage == 13 || ProbeStage == 15 || ProbeStage == 17 || ProbeStage == 19) &&
				(!Item->IsCarried() || Pawn->GetCarriedItem() != Item || Pawn->GetCurrentTool() != ELakesideTool::Hand)) return Fail();
			if ((ProbeStage == 4 || ProbeStage == 14) && (Item->IsCarried() || !FMath::IsNearlyEqual(Item->GetActorLocation().Z,36.,1.))) return Fail();
			if (ProbeStage == 14 && (!bCarryBounceSampled || Item->IsActorTickEnabled()
				|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001))) return Fail();
			if ((ProbeStage == 6 || ProbeStage == 8) && (!Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding() ||
				!Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001) ||
				!Item->GetActorLocation().Equals(Slot->GetActorLocation(),0.1))) return Fail();
			if (ProbeStage == 16 && (!Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding() || !bCarrySlideSampled || !bCarryLandedSampled
				|| Item->IsActorTickEnabled() || !Slot->IsOccupied() || !Slot->HasLandedNotified()
				|| Item->GetItemMeshCollisionEnabled() != ECollisionEnabled::QueryAndPhysics
				|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)
				|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(),0.1))) return Fail();
			if (ProbeStage == 18 && (!bCarrySlideResetDone || Pawn->GetCarriedItem() || !CarryResetClean(Item, Slot))) return Fail();
			if (ProbeStage == 20 && (!bCarrySilentInterruptDone || !Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding()
				|| Item->IsActorTickEnabled() || !Slot->IsOccupied() || Slot->HasLandedNotified() || Slot->IsGuidePadVisible()
				|| Item->GetItemMeshCollisionEnabled() != ECollisionEnabled::QueryAndPhysics
				|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)
				|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(),0.1))) return Fail();
			if (ProbeStage == 22)
			{
				const bool bHearthFull = bCarryHearthShot && CarryHearthSamples >= 2 && CarryHearthMinGap > 0.0 && CarryHearthMinGap < 1e8;
				if ((!bHearthFull && !bCarryHearthDegraded) || !Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding() || !Slot->IsOccupied() || !Slot->HasLandedNotified()
					|| Item->IsActorTickEnabled() || !Item->GetActorLocation().Equals(Slot->GetActorLocation(), 0.1)) return Fail();
			}
			if (ProbeStage == 21 && (!Item->IsInstalled() || Item->IsCarried() || Item->IsInstallSliding() || !Slot->IsOccupied() || Slot->HasLandedNotified()
				|| Item->IsActorTickEnabled() || Item->GetItemMeshCollisionEnabled() != ECollisionEnabled::QueryAndPhysics
				|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001)
				|| !Item->GetActorLocation().Equals(Slot->GetActorLocation(),0.1))) return Fail();
			if (ProbeStage == 7 && (Item->IsInstalled() || Item->IsActorTickEnabled() || Item->IsInstallSliding()
				|| !Item->GetVisualPivotRelativeScale().Equals(FVector::OneVector, 0.001))) return Fail();
			if (ProbeStage == 12 && (Item->IsCarried() || Item->IsActorTickEnabled() || Pawn->GetCarriedItem() ||
				!Item->GetActorLocation().Equals(FVector(20,285,36),0.1))) return Fail();
			ProbeFrame = 0;
			++ProbeStage;
			return true;
		}
		bool bOrderFlowShot = false;
		int32 OrderPhase = 0;
		int32 FlowExpectedBalance = 1120;
		FName FlowPlacedId;
		int32 FlowSub = 0;
		float FlowStageAt = 0;
		float FlowSubAt = 0;
		float FlowActionAt = 0;
		float FlowLastAnswerTry = -100.f;
		float FlowWalkLegCm = 0;
		float FlowTotalWalkCm = 0;
		float FlowMinOutdoorZ = 9999.f;
		FVector FlowPrevFrameLoc = FVector::ZeroVector;
		bool bFlowPrevLocSet = false;
		bool bFlowMidShot = false;
		bool bFlowHaveCandidate = false;
		bool bFlowSprintDown = false;
		FVector FlowChosenRot = FVector::ZeroVector;
		int32 FlowYawIdx = 0;
		int32 FlowPitchIdx = 0;
		int32 FlowStandIdx = 0;
		int32 FlowExpectedPrice = 240;
		int32 FlowPlacedPrice = 0;
		FVector FlowPlacedLoc = FVector::ZeroVector;
		bool bFlowWalkInit = false;
		FVector WalkGoal = FVector::ZeroVector;
		FBox WalkBounds = FBox(ForceInit);
		float WalkCell = 50.f;
		int32 WalkMode = 0;
		float WalkTolerance = 25.f;
		int32 WalkIdx = 0;
		int32 WalkRepaths = 0;
		float WalkBestDist = 1e20f;
		float WalkProgressAt = 0.f;
		TArray<FVector> WalkPts;
		TWeakObjectPtr<ALakesideDirtActor> FlowDirt;
		TWeakObjectPtr<ALakesideRepairSpotActor> FlowSpot;
		TWeakObjectPtr<ALakesideDoorActor> FlowStudyDoor;
		TWeakObjectPtr<ALakesideDoorActor> FlowFrontDoor;

		float CleanPausedProgress = 0;
		float CleanTierOneSeconds = 0;
		float RenoStageAt = 0;


		float RepairFirstSeconds = 0;
		float RepairClickAt = 0;
		float RepairHitAt = 0;
		float RepairFinalHitAt = 0;
		float RepairSyncClickAt = -1.0f;
		int32 RepairHitsBeforeClick = 0;
		bool bRepairSyncChecked = false;
		bool bRepairWasSettling = false;
		bool bRepairMidSinkShot = false;
		bool bRepairSettleShot = false;
		bool bRepairLandShot = false;
		bool bRepairSawMidSink = false;
		bool bCleanMidShotRequested = false;
		float CleanMidShotAt = -1.0f;
		FVector CleanAimPoint = FVector::ZeroVector;
		bool TickRepairShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesideRepairSpotActor* Spot = nullptr;
			for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) Spot = *It;
			auto Fail = [this]() {
				UE_LOG(LogLakeside, Error, TEXT("RepairQA failed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("RepairQA.Failed")); return false;
			};
			if (!Save || !Reno || !Spot) return Fail();
			auto Key = [PC](FKey K, EInputEvent Event) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Click = [&]() { Key(EKeys::LeftMouseButton, IE_Pressed); Key(EKeys::LeftMouseButton, IE_Released); };
			if (ProbeStage == 10) {
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("RepairQA completed input cooldown hold reset reload upgrade"));
				FPlatformMisc::RequestExit(false, TEXT("RepairQA.Done")); return false;
			}
			if (ProbeFrame++ == 0) {
				RenoStageAt = Age; RepairClickAt = Age; RepairHitAt = 0; RepairFinalHitAt = 0;
				RepairSyncClickAt = -1.0f; bRepairSyncChecked = false; bRepairWasSettling = false;
				bRepairMidSinkShot = false; bRepairSettleShot = false; bRepairLandShot = false; bRepairSawMidSink = false;
				if (ProbeStage == 0) {
					Save->ResetSaveData(); Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(-2565,5880,124),false,nullptr,ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
				}
				if (ProbeStage == 6) {
					Spot->ResetRepairState(); Spot->Strike(nullptr);
				}
				if (ProbeStage == 8 || ProbeStage == 9) Spot->ResetRepairState();
				if (ProbeStage == 7) {
					if (!Save->LoadFromDisk()) return Fail();
					Reno->RegisterRepairSpot(Spot);
				}
				if (ProbeStage >= 8) Save->SetToolLevel(ProbeStage == 9 ? 2 : 1, false);
				PC->SetControlRotation((Spot->GetActorLocation()+FVector(0,0,5)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			}
			if (ProbeFrame == 4) {
				if (ProbeStage == 1) { Key(EKeys::E,IE_Pressed); Key(EKeys::E,IE_Released); }
				if (ProbeStage == 2) { RepairSyncClickAt = Age; RepairHitsBeforeClick = Spot->GetHitsDone(); Click(); Click(); }
				if (ProbeStage == 3) { RepairSyncClickAt = Age; RepairHitsBeforeClick = Spot->GetHitsDone(); Key(EKeys::LeftMouseButton,IE_Pressed); }
				if (ProbeStage == 4) { RepairSyncClickAt = Age; RepairHitsBeforeClick = Spot->GetHitsDone(); Click(); }
				if (ProbeStage == 5) Click();
			}
			if (ProbeStage >= 8 && Age - RepairClickAt >= .02f) {
				PC->SetControlRotation((Spot->GetActorLocation()+FVector(0,0,5)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				Click(); RepairClickAt = Age;
			}
			if (ProbeStage >= 2 && ProbeStage <= 4) {
				auto* Board = Cast<UStaticMeshComponent>(Spot->GetDefaultSubobjectByName(TEXT("BrokenPlankA")));
				if (!Board || !Board->GetComponentScale().Equals(Spot->GetActorScale3D() * Board->GetRelativeScale3D(),.001)) return Fail();
				const float Pitch = Board->GetRelativeRotation().Pitch;
				const int32 HitsNow = Spot->GetHitsDone();
				if (RepairSyncClickAt >= 0.0f && !bRepairSyncChecked)
				{
					if (HitsNow > RepairHitsBeforeClick)
					{
						const float SyncDelay = Age - RepairSyncClickAt;
						if (SyncDelay < 0.05f || SyncDelay > 0.30f) return Fail();
						bRepairSyncChecked = true;
					}
					else if (Age - RepairSyncClickAt >= 0.30f) return Fail();
				}
				const float TargetPitch = (1.0f - static_cast<float>(HitsNow) / FMath::Max(1, Spot->GetMaxHits())) * 5.8f;
				const float PreviousPitch = (1.0f - static_cast<float>(FMath::Max(0, HitsNow - 1)) / FMath::Max(1, Spot->GetMaxHits())) * 5.8f;
				if (Spot->IsSinking())
				{
					if (!Board->IsVisible() || Board->GetCollisionEnabled() == ECollisionEnabled::NoCollision) return Fail();
					if (Pitch < TargetPitch - 0.01f || Pitch > 5.85f) return Fail();
					if (Pitch > TargetPitch + 0.05f && Pitch < PreviousPitch - 0.02f)
					{
						bRepairSawMidSink = true;
						if (ProbeStage == 2 && !bRepairMidSinkShot)
						{
							bRepairMidSinkShot = true;
							FScreenshotRequest::RequestScreenshot(true);
						}
					}
				}
				if (Spot->IsSettlingFinal())
				{
					bRepairWasSettling = true;
					if (!Board->IsVisible() || Board->GetCollisionEnabled() == ECollisionEnabled::NoCollision) return Fail();
					if (Pitch > 1.95f || Pitch < -0.01f) return Fail();
					if (Spot->HasCompletionNotified()) return Fail();
					if (!bRepairSettleShot && Pitch < 0.5f && Pitch > 0.02f)
					{
						bRepairSettleShot = true;
						FScreenshotRequest::RequestScreenshot(true);
					}
				}
				else if (bRepairWasSettling)
				{
					bRepairWasSettling = false;
					if (!bRepairLandShot)
					{
						bRepairLandShot = true;
						FScreenshotRequest::RequestScreenshot(true);
					}
					if (Board->IsVisible() || Board->GetCollisionEnabled() != ECollisionEnabled::NoCollision || !Spot->HasCompletionNotified()) return Fail();
				}
			}
			const float Elapsed = Age - RenoStageAt;
			if (ProbeStage == 6 && Elapsed >= .08f && Spot->GetHitsDone() > 0) Spot->ResetRepairState();
			if (Elapsed > 4) return Fail();
			if (ProbeStage >= 8) {
				if (Spot->GetHitsDone() > 0 && RepairHitAt == 0) RepairHitAt = Age;
				if (Spot->GetHitsDone() >= Spot->GetMaxHits() && RepairFinalHitAt == 0) RepairFinalHitAt = Age;
				if (!Spot->IsRepaired() || Spot->IsSettlingFinal()) return true;
				// Tier comparison uses first impact to the final HitsDone jump.
				// Anchoring on that frame (not on a settle probe frame that a
				// hitch could skip past) keeps the common 0.24s settle, which
				// would dilute the cooldown difference, out of the comparison.
				const float ImpactSpan = (RepairFinalHitAt > 0 ? RepairFinalHitAt : Age) - RepairHitAt;
				if (ProbeStage == 8) RepairFirstSeconds = ImpactSpan;
				if (ProbeStage == 9 && ImpactSpan >= RepairFirstSeconds * .9f) return Fail();
			} else if (Elapsed < .7f || ProbeFrame < 6) return true;
			Key(EKeys::LeftMouseButton,IE_Released);
			const int Expected = (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 6) ? 0 :
				ProbeStage == 2 ? 1 : ProbeStage == 3 ? 2 : Spot->GetMaxHits();
			if (Spot->GetHitsDone() != Expected || Spot->IsRepaired() != (Expected == Spot->GetMaxHits())) return Fail();
			if ((ProbeStage == 2 || ProbeStage == 3 || ProbeStage == 4) && (!bRepairSawMidSink || !bRepairSyncChecked)) return Fail();
			if (ProbeStage == 4 && (Spot->IsSettlingFinal() || !Spot->HasCompletionNotified())) return Fail();
			auto* Board = Cast<UStaticMeshComponent>(Spot->GetDefaultSubobjectByName(TEXT("BrokenPlankA")));
			auto* Pivot = Cast<USceneComponent>(Spot->GetDefaultSubobjectByName(TEXT("VisualPivot")));
			if (!Board || !Pivot || Board->IsVisible() == Spot->IsRepaired() ||
				(Board->GetCollisionEnabled() == ECollisionEnabled::NoCollision) != Spot->IsRepaired() ||
				!Pivot->GetRelativeScale3D().Equals(FVector::OneVector,.001) || Spot->IsActorTickEnabled()) return Fail();
			if (ProbeStage == 1 && Pawn->GetCurrentTool() != ELakesideTool::Hammer) return Fail();
			UE_LOG(LogLakeside, Display, TEXT("RepairQA stage=%d hits=%d elapsed=%.3f pitch=%.3f strike_span=%.3f prompt=%s"),
				ProbeStage, Spot->GetHitsDone(),Elapsed,Board->GetRelativeRotation().Pitch,RepairHitAt > 0 ? Age - RepairHitAt : 0.f,*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
			if (ProbeStage == 0 || ProbeStage == 5) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame=0; ++ProbeStage; return true;
		}

		bool TickToolPillShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
			auto* Reno = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
			ALakesideRepairSpotActor* Spot = nullptr;
			ALakesideDirtActor* Dirt = nullptr;
			ALakesidePaintWallActor* Wall = nullptr;
			for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) Spot = *It;
			for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Dirt_Porch"))) Dirt = *It;
			for (TActorIterator<ALakesidePaintWallActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			auto Fail = [&](const TCHAR* Why)
			{
				UE_LOG(LogLakeside, Error, TEXT("ToolPillQA failed stage=%d why=%s"), ProbeStage, Why);
				FPlatformMisc::RequestExit(false, TEXT("ToolPillQA.Failed"));
				return false;
			};
			if (!HUD || !Save || !Reno || !Spot || !Dirt || !Wall) return Fail(TEXT("missing actors"));
			if (ProbeStage == 10)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("ToolPillQA completed focus clear reset reload"));
				FPlatformMisc::RequestExit(false, TEXT("ToolPillQA.Done"));
				return false;
			}
			if (bRequestedShot)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				bRequestedShot = false;
				++ProbeStage;
				ProbeFrame = 0;
				RenoStageAt = Age;
				return true;
			}
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (ProbeStage == 0)
				{
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					Save->SetToolLevel(1, false);
					Pawn->SetActorLocation(FVector(-2565, 5880, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hammer);
					PC->SetControlRotation(FRotator(12.0f, -90.0f, 0.0f));
				}
				else if (ProbeStage == 1)
				{
					const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					PC->SetControlRotation((Spot->GetActorLocation() + FVector(0, 0, 5) - Eye).Rotation());
				}
				else if (ProbeStage == 2)
				{
					Reno->CompleteAllForPreview();
				}
				else if (ProbeStage == 3)
				{
					Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(-675, -120, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Mop);
					PC->SetControlRotation(FRotator(10.0f, 180.0f, 0.0f));
				}
				else if (ProbeStage == 4)
				{
					const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					PC->SetControlRotation((Dirt->GetActorLocation() - Eye).Rotation());
				}
				else if (ProbeStage == 5)
				{
					Reno->CompleteAllForPreview();
				}
				else if (ProbeStage == 6)
				{
					Reno->ResetAllForPreview();
					const FVector StripLocal(0, -Wall->WallDimensions.Y * 0.5f + 0.5f * Wall->WallDimensions.Y / Wall->GetTotalStripCount(), 0.0f);
					const FVector StripWorld = Wall->GetActorTransform().TransformPosition(StripLocal);
					const FVector FaceNormal = Wall->GetActorTransform().TransformVector(FVector(1.0, 0.0, 0.0)).GetSafeNormal();
					Pawn->SetActorLocation(StripWorld + FaceNormal * 215.0f - FVector(0.0, 0.0, 88.0f - 112.0f), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Roller);
					PC->SetControlRotation(FRotator(6.0f, FaceNormal.Rotation().Yaw, 0.0f));
				}
				else if (ProbeStage == 7)
				{
					const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const FVector Target = Wall->GetActorTransform().TransformPosition(
						FVector(0, -Wall->WallDimensions.Y * 0.5f + 0.5f * Wall->WallDimensions.Y / Wall->GetTotalStripCount(), Wall->WallDimensions.Z * 0.5f));
					PC->SetControlRotation((Target - Eye).Rotation());
				}
				else if (ProbeStage == 8)
				{
					Reno->CompleteAllForPreview();
					Pawn->SetCurrentTool(ELakesideTool::Hammer);
					Pawn->SetActorLocation(FVector(-2565, 5880, 124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(12.0f, -90.0f, 0.0f));
				}
				else if (ProbeStage == 9)
				{
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					if (!Save->LoadFromDisk()) return Fail(TEXT("load from disk"));
					Reno->RegisterRepairSpot(Spot);
					Reno->RegisterDirt(Dirt);
				}
			}
			if (Age - RenoStageAt < 0.45f || ProbeFrame < 8) return true;
			if (!HUD->IsToolPromptVisible()) return Fail(TEXT("tool pill hidden"));
			struct FStageExpect
			{
				const TCHAR* Name;
				const TCHAR* Expected;
			};
			static const FStageExpect Expectations[] = {
				{ TEXT("tool_pill_0_hammer_unfocused"), TEXT("点击左键钉牢木板") },
				{ TEXT("tool_pill_1_hammer_aim"), TEXT("按 1 收起锤子") },
				{ TEXT("tool_pill_2_hammer_all_done"), TEXT("木板都已钉牢\n按 1 收起锤子") },
				{ TEXT("tool_pill_3_mop_unfocused"), TEXT("按住左键擦掉污渍") },
				{ TEXT("tool_pill_4_mop_aim"), TEXT("按 1 收起拖把") },
				{ TEXT("tool_pill_5_mop_all_done"), TEXT("污渍都已擦净\n按 1 收起拖把") },
				{ TEXT("tool_pill_6_roller_unfocused"), TEXT("按住左键刷墙，按 C 换色\n当前漆色 暖米白") },
				{ TEXT("tool_pill_7_roller_aim"), TEXT("按 C 换色\n当前漆色 暖米白") },
				{ TEXT("tool_pill_8_hammer_complete_now"), TEXT("木板都已钉牢\n按 1 收起锤子") },
				{ TEXT("tool_pill_9_hammer_after_load"), TEXT("点击左键钉牢木板") },
			};
			if (ProbeStage < 0 || ProbeStage >= UE_ARRAY_COUNT(Expectations)) return Fail(TEXT("bad stage"));
			const FText Expected = FText::FromString(Expectations[ProbeStage].Expected);
			const FText Actual = HUD->GetToolPromptText();
			if (!Actual.EqualTo(Expected) || !Pawn->GetToolDetailText().EqualTo(Expected))
			{
				UE_LOG(LogLakeside, Error, TEXT("ToolPillQA stage=%d expected=[%s] actual=[%s] detail=[%s]"),
					ProbeStage, *Expected.ToString().Replace(TEXT("\n"), TEXT(" ")),
					*Actual.ToString().Replace(TEXT("\n"), TEXT(" ")),
					*Pawn->GetToolDetailText().ToString().Replace(TEXT("\n"), TEXT(" ")));
				return Fail(TEXT("tool text mismatch"));
			}
			UE_LOG(LogLakeside, Display, TEXT("ToolPillQA stage=%d text=%s"),
				ProbeStage, *Actual.ToString().Replace(TEXT("\n"), TEXT(" ")));
			FScreenshotRequest::RequestScreenshot(FString(Expectations[ProbeStage].Name), true, false);
			bRequestedShot = true;
			return true;
		}

		bool TickRepairStandShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesideRepairSpotActor* Spot = nullptr;
			for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) Spot = *It;
			auto Fail = [this](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("RepairStandQA failed stage=%d why=%s"), ProbeStage, Why);
				FPlatformMisc::RequestExit(false, TEXT("RepairStandQA.Failed")); return false;
			};
			if (!Save || !Reno || !Spot) return Fail(TEXT("missing subsystem or spot"));
			auto* Board = Cast<UStaticMeshComponent>(Spot->GetDefaultSubobjectByName(TEXT("BrokenPlankA")));
			if (!Board) return Fail(TEXT("missing plank"));
			auto Key = [PC](FKey K, EInputEvent Event) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Click = [&]() { Key(EKeys::LeftMouseButton, IE_Pressed); Key(EKeys::LeftMouseButton, IE_Released); };
			auto SupportPart = [&]() -> FString {
				FHitResult Hit;
				FCollisionQueryParams Params(SCENE_QUERY_STAT(LakesideStandSupport), false, Pawn);
				if (!World->LineTraceSingleByChannel(Hit, Pawn->GetActorLocation(), Pawn->GetActorLocation() - FVector(0,0,120), ECC_Visibility, Params))
					return TEXT("None");
				return Hit.GetComponent() ? Hit.GetComponent()->GetName() : (Hit.GetActor() ? Hit.GetActor()->GetName() : TEXT("None"));
			};

			if (ProbeFrame++ == 0)
			{
				Save->ResetSaveData(); Reno->ResetAllForPreview(); Spot->ResetRepairState();
				Pawn->SetCurrentTool(ELakesideTool::Hand);
				// Drop onto the loose board from 110cm above the spot origin so
				// the capsule lands on the real collision surface under gravity.
				Pawn->SetActorLocation(Spot->GetActorLocation() + FVector(0,0,110), false, nullptr, ETeleportType::TeleportPhysics);
				StandShotStart = Age;
				StandShotLastClick = -1.f; StandShotClicks = 0; StandShotLastHits = 0;
				StandShotInitialZ = 0.f; StandShotPrevZ = Pawn->GetActorLocation().Z;
				StandShotMaxStep = 0.f; StandShotMinZ = 1e9f; StandShotMaxZ = -1e9f;
				StandShotZBeforeLand = 0.f; StandShotZAfterLand = 0.f; StandShotLastSample = -1.f;
				bStandSettledOnPlank = false; bStandMidSinkShot = false;
				bStandSettleShot = false; bStandFinalShot = false; bStandLandShot = false; bStandWasSettling = false;
			}
			if (FScreenshotRequest::IsScreenshotRequested()) return true;
			const float Elapsed = Age - StandShotStart;
			// Look down at the raised end of the board right beneath our feet.
			const FVector AimPoint = Spot->GetActorLocation() + FVector(18.f, 0.f, 5.f);
			PC->SetControlRotation((AimPoint - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			if (ProbeStage == 0 && Elapsed >= 0.25f)
			{
				ProbeStage = 1;
				Key(EKeys::E, IE_Pressed); Key(EKeys::E, IE_Released);
			}
			const float Z = Pawn->GetActorLocation().Z;
			if (Elapsed >= 0.40f && !bStandSettledOnPlank)
			{
				bStandSettledOnPlank = true;
				StandShotInitialZ = Z;
				StandShotPrevZ = Z;
				const FString Support = SupportPart();
				UE_LOG(LogLakeside, Display, TEXT("RepairStandQA begin z=%.2f support=%s tool=%d pitch=%.2f"),
					Z, *Support, int32(Pawn->GetCurrentTool()), PC->GetControlRotation().Pitch);
				if (Pawn->GetCurrentTool() != ELakesideTool::Hammer || Support != TEXT("BrokenPlankA")) return Fail(TEXT("not standing on plank with hammer"));
				if (Z < 126.f || Z > 135.f) return Fail(TEXT("unexpected initial plank Z"));
				if (!bStandMidSinkShot)
				{
					bStandMidSinkShot = true;
					StandShotPrevZ = Z;
					FScreenshotRequest::RequestScreenshot(true);
					return true;
				}
			}
			if (bStandSettledOnPlank && Elapsed >= 0.40f)
			{
				const float Step = FMath::Abs(Z - StandShotPrevZ);
				if (Step > StandShotMaxStep) StandShotMaxStep = Step;
				StandShotMinZ = FMath::Min(StandShotMinZ, Z);
				StandShotMaxZ = FMath::Max(StandShotMaxZ, Z);
				StandShotPrevZ = Z;
				if (StandShotLastSample < 0.f || Elapsed - StandShotLastSample >= 0.05f)
				{
					StandShotLastSample = Elapsed;
					UE_LOG(LogLakeside, Display, TEXT("RepairStandQA sample elapsed=%.3f z=%.2f step=%.3f hits=%d pitch=%.3f"),
						Elapsed, Z, Step, Spot->GetHitsDone(), Board->GetRelativeRotation().Pitch);
				}
				if (StandShotClicks < Spot->GetMaxHits() && Elapsed >= 0.55f + StandShotClicks * 0.45f &&
					(StandShotLastClick < 0.f || Elapsed - StandShotLastClick >= 0.42f))
				{
					FHitResult AimHit;
					FCollisionQueryParams AimParams(SCENE_QUERY_STAT(LakesideStandAim), false, Pawn);
					const FVector CamLoc = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const bool bAimHit = World->LineTraceSingleByChannel(AimHit, CamLoc, CamLoc + Pawn->GetFirstPersonCamera()->GetForwardVector() * 290.f, ECC_Visibility, AimParams);
					const FString Target = bAimHit && AimHit.GetComponent() ? AimHit.GetComponent()->GetName() : TEXT("None");
					UE_LOG(LogLakeside, Display, TEXT("RepairStandQA click=%d elapsed=%.3f z=%.2f target=%s hits=%d"),
						StandShotClicks + 1, Elapsed, Z, *Target, Spot->GetHitsDone());
					Click(); ++StandShotClicks; StandShotLastClick = Elapsed;
				}
				if (Spot->GetHitsDone() > StandShotLastHits)
				{
					StandShotLastHits = Spot->GetHitsDone();
					UE_LOG(LogLakeside, Display, TEXT("RepairStandQA hit=%d clicks=%d elapsed=%.3f z=%.2f support=%s pitch=%.3f sinking=%d settling=%d"),
						StandShotLastHits, StandShotClicks, Elapsed, Z, *SupportPart(), Board->GetRelativeRotation().Pitch,
						int32(Spot->IsSinking()), int32(Spot->IsSettlingFinal()));
				}
				if (Spot->IsSinking() && !Spot->IsSettlingFinal() && !bStandSettleShot &&
					Board->GetRelativeRotation().Pitch < 5.4f && Board->GetRelativeRotation().Pitch > 4.0f)
				{
					bStandSettleShot = true;
					StandShotPrevZ = Z;
					FScreenshotRequest::RequestScreenshot(true);
					return true;
				}
				if (Spot->IsSettlingFinal())
				{
					bStandWasSettling = true;
					StandShotZBeforeLand = Z;
					if (!Board->IsVisible() || Board->GetCollisionEnabled() == ECollisionEnabled::NoCollision) return Fail(TEXT("plank hidden before settle"));
					if (!bStandFinalShot && Board->GetRelativeRotation().Pitch < 1.0f && Board->GetRelativeRotation().Pitch > 0.02f)
					{
						bStandFinalShot = true;
						StandShotPrevZ = Z;
						FScreenshotRequest::RequestScreenshot(true);
						return true;
					}
				}
				else if (bStandWasSettling)
				{
					bStandWasSettling = false;
					if (Board->IsVisible() || Board->GetCollisionEnabled() != ECollisionEnabled::NoCollision || !Spot->HasCompletionNotified())
						return Fail(TEXT("landing state invalid"));
					if (StandShotZBeforeLand <= 0.f) StandShotZBeforeLand = Z;
				}
				if (Spot->IsRepaired() && !Spot->IsSettlingFinal() && StandShotZBeforeLand > 0.f &&
					Elapsed - StandShotLastClick > 0.35f)
				{
					StandShotZAfterLand = Z;
					if (!bStandLandShot)
					{
						bStandLandShot = true;
						StandShotPrevZ = Z;
						FScreenshotRequest::RequestScreenshot(true);
						return true;
					}
					const FString Support = SupportPart();
					UE_LOG(LogLakeside, Display, TEXT("RepairStandQA complete initialZ=%.2f minZ=%.2f maxZ=%.2f maxStep=%.3f zBeforeLand=%.2f zAfterLand=%.2f hits=%d clicks=%d support=%s repaired=%d notified=%d"),
						StandShotInitialZ, StandShotMinZ, StandShotMaxZ, StandShotMaxStep, StandShotZBeforeLand, StandShotZAfterLand,
						Spot->GetHitsDone(), StandShotClicks, *Support, int32(Spot->IsRepaired()), int32(Spot->HasCompletionNotified()));
					if (StandShotClicks != Spot->GetMaxHits() || Spot->GetHitsDone() != Spot->GetMaxHits()) return Fail(TEXT("missed strike"));
					if (Support == TEXT("BrokenPlankA") || Support == TEXT("None") || Z < 120.f || Z > 128.f) return Fail(TEXT("unsupported after landing"));
					if (StandShotMaxStep > 8.f || FMath::Abs(StandShotZAfterLand - StandShotZBeforeLand) > 10.f) return Fail(TEXT("excessive Z jump"));
					UE_LOG(LogLakeside, Display, TEXT("RepairStandQA completed standing plank strikes"));
					FPlatformMisc::RequestExit(false, TEXT("RepairStandQA.Done")); return false;
				}
			}
			if (Elapsed > 6.f) return Fail(TEXT("timeout"));
			return true;
		}

		bool TickCleanShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesideDirtActor* Dirt = nullptr;
			for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Dirt_Porch"))) Dirt = *It;
			auto Fail = [this]()
			{
				UE_LOG(LogLakeside, Error, TEXT("CleanQA failed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("CleanQA.Failed")); return false;
			};
			if (!Dirt || !Save || !Reno) return Fail();
			auto Input = [PC](FKey Key, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), Key, Event, FPlatformTime::Cycles64()));
			};
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				bCleanMidShotRequested = false;
				CleanMidShotAt = -1.0f;
				CleanAimPoint = Dirt->GetActorLocation() + FVector(55.0f, 40.0f, 0.0f);
				if (ProbeStage == 0)
				{
					Save->ResetSaveData(); Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(-675, -120, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
					// Seed one completed stain to exercise the actual remaining-stain guidance.
					for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
						if (*It != Dirt) { It->SetCleanedInstant(false); break; }
				}
				if (ProbeStage == 1) { Input(EKeys::E, IE_Pressed); Input(EKeys::E, IE_Released); }
				if (ProbeStage == 4) PC->SetControlRotation(FRotator(15, 180, 0));
				if (ProbeStage == 5) Pawn->SetCurrentTool(ELakesideTool::Hammer);
				if (ProbeStage == 6) Pawn->SetCurrentTool(ELakesideTool::Mop);
				if (ProbeStage == 7 || ProbeStage == 9 || ProbeStage == 10)
				{
					Dirt->ResetDirtState();
					Save->SetToolLevel(ProbeStage == 10 ? 2 : 1, false);
				}
				if (ProbeStage == 8)
				{
					if (!Save->LoadFromDisk()) return Fail();
					Reno->RegisterDirt(Dirt);
				}
				if (ProbeStage != 4)
				{
					const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const FVector AimTarget = (ProbeStage == 2) ? CleanAimPoint : Dirt->GetActorLocation();
					PC->SetControlRotation((AimTarget - Eye).Rotation());
				}
			}
			const bool bScrub = ProbeStage == 2 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 6 || ProbeStage >= 9;
			if (ProbeFrame == 3 && bScrub) Input(EKeys::LeftMouseButton, IE_Pressed);
			if (Age - RenoStageAt > 4) return Fail();
			if (ProbeStage == 2)
			{
				if (Dirt->GetCleanProgress() < 0.50f) return true;
				if (!Dirt->HasLastHitPoint()) return Fail();
				if ((Dirt->GetLastHitPoint() - Dirt->GetActorLocation()).Size2D() < 12.0f) return Fail();
				if ((Dirt->GetLastHitPoint() - CleanAimPoint).Size() > 30.0f) return Fail();
				if (Dirt->GetLastHitNormal().Z < 0.5f) return Fail();
				// Let the latest burst travel a few centimeters before capturing,
				// so the chips clear the interact prompt box in the still frame.
				if (CleanMidShotAt < 0.0f) CleanMidShotAt = Age;
				if (Age - CleanMidShotAt < 0.07f) return true;
				if (!bCleanMidShotRequested && FScreenshotRequest::IsScreenshotRequested()) return true;
				if (!bCleanMidShotRequested)
				{
					bCleanMidShotRequested = true;
					FScreenshotRequest::RequestScreenshot(true);
				}
				CleanPausedProgress = Dirt->GetCleanProgress();
			}
			else if (ProbeStage == 6 || ProbeStage >= 9)
			{
				if (!Dirt->IsCleaned()) return true;
				if (ProbeStage == 9) CleanTierOneSeconds = Age - RenoStageAt;
				if (ProbeStage == 10 && Age - RenoStageAt >= CleanTierOneSeconds * 0.9f) return Fail();
			}
			else
			{
				if (Age - RenoStageAt < 0.65f) return true;
				if (ProbeStage >= 3 && ProbeStage <= 5 && !FMath::IsNearlyEqual(Dirt->GetCleanProgress(), CleanPausedProgress)) return Fail();
				if ((ProbeStage == 0 || ProbeStage == 7) && (Dirt->IsCleaned() || Dirt->GetCleanProgress() != 0)) return Fail();
				if (ProbeStage == 1 && Pawn->GetCurrentTool() != ELakesideTool::Mop) return Fail();
				if (ProbeStage == 8 && !Dirt->IsCleaned()) return Fail();
				if (ProbeStage == 3 && !Pawn->GetInteractComponent()->GetFocusedPrompt().ToString().Contains(TEXT("%"))) return Fail();
				if (ProbeStage == 7 && Dirt->IsActorTickEnabled()) return Fail();
				if (ProbeStage == 8 && Pawn->GetInteractComponent()->GetFocusedActor() == Dirt) return Fail();
			}
			Input(EKeys::LeftMouseButton, IE_Released);
			UE_LOG(LogLakeside, Display, TEXT("CleanQA stage=%d progress=%.3f elapsed=%.3f prompt=%s"), ProbeStage,
				Dirt->GetCleanProgress(), Age - RenoStageAt, *Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
			if (ProbeStage == 0 || ProbeStage == 3 || ProbeStage == 8) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame = 0;
			if (++ProbeStage == 11)
			{
				UE_LOG(LogLakeside, Display, TEXT("CleanQA completed input pause aim tool reset reload upgrade"));
				FPlatformMisc::RequestExit(false, TEXT("CleanQA.Done")); return false;
			}
			return true;
		}

		bool TickSettlementShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto Fail = [this]()
			{
				UE_LOG(LogLakeside, Error, TEXT("SettlementQA failed stage=%d"), ProbeStage);
				FPlatformMisc::RequestExit(false, TEXT("SettlementQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission) return Fail();
			const bool bBonus = ProbeStage >= 6;
			const int32 Step = ProbeStage % 6;
			auto Enter = [PC]()
			{
				for (EInputEvent Event : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), EKeys::Enter, Event, FPlatformTime::Cycles64()));
			};
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (Step == 0)
				{
					HUD->CloseDevice();
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0, 0, 0));
					HUD->ToggleDevice(true);
					HUD->SetOsPage(0);
					Enter(); // Accept from the actual mail input path.
				}
				if (Step == 1) Enter(); // Incomplete shed must refuse delivery.
				if (Step == 2)
				{
					// Seed completed work; this test covers settlement, not all six renovation verbs.
					Reno->CompleteAllForPreview();
					// Finish the preview's asynchronous bin animations before checking bonus eligibility.
					for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) It->SetClearedInstant();
					for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) It->MarkInstalled(nullptr, true);
					if (!bBonus)
					{
						for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
							if (!It->ActorHasTag(TEXT("M2_Dirt_Shed"))) { It->ResetDirtState(); break; }
					}
					// Refresh canonical actor-driven errands after seeding.
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It) { Reno->NotifyRepairCompleted(*It); break; }
					if (!Reno->AreShedErrandsDone() || Reno->AreHomeErrandsDone() != bBonus) return Fail();
					Enter();
				}
				if (Step == 3) { Enter(); Enter(); } // No repeated payment.
				if (Step == 4)
				{
					Save->SetCommissionState(ELakesideCommissionState::NotAccepted, 0, 0, false);
					Save->SetBalance(1, false);
					Save->SetToolLevel(1, false);
					Save->SetBeaconLit(false, false);
					if (!Save->LoadFromDisk()) return Fail();
					HUD->CloseDevice(); HUD->ToggleDevice(true); HUD->SetOsPage(0);
				}
				if (Step == 5) { HUD->SetOsPage(3); Enter(); HUD->SetOsPage(0); }
			}
			if (Age - RenoStageAt < 1.0f) return true;
			const int32 ExpectedBonus = bBonus ? 300 : 0;
			if (!HUD->IsDesktopOpen()) return Fail();
			if (Step < 2)
			{
				if (!Commission->IsAccepted() || Save->GetBalance() != 160) return Fail();
			}
			else if (!Commission->IsDelivered() || Commission->GetLastBasePayout() != 1200 ||
				Commission->GetLastBonusPayout() != ExpectedBonus || Save->GetBalance() != 1360 + ExpectedBonus ||
				Save->GetToolLevel() != 2 || !Save->IsBeaconLit()) return Fail();
			UE_LOG(LogLakeside, Display, TEXT("SettlementQA stage=%d bonus=%d balance=%d"), ProbeStage, Commission->GetLastBonusPayout(), Save->GetBalance());
			if (Step == 3 || Step == 4) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame = 0;
			if (++ProbeStage == 12)
			{
				UE_LOG(LogLakeside, Display, TEXT("SettlementQA completed both payouts repeat reload"));
				FPlatformMisc::RequestExit(false, TEXT("SettlementQA.Done")); return false;
			}
			return true;
		}

		bool TickWave1Shot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>();
			auto Fail = [this](const TCHAR* Reason)
			{
				UE_LOG(LogLakeside, Error, TEXT("Wave1QA failed stage=%d reason=%s"), ProbeStage, Reason);
				FPlatformMisc::RequestExit(false, TEXT("Wave1QA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !TimeSub) return Fail(TEXT("missing subsystem"));
			auto Enter = [PC]()
			{
				for (EInputEvent Event : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), EKeys::Enter, Event, FPlatformTime::Cycles64()));
			};
			auto ByLabel = [World](const TCHAR* Label) -> AActor*
			{
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel() == Label) return *It;
				return nullptr;
			};
			auto PierSpots = [World]()
			{
				TArray<ALakesideRepairSpotActor*> Spots;
				for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
					if (It->ActorHasTag(TEXT("M3_Repair_PierLamp"))) Spots.Add(*It);
				Spots.Sort([](const ALakesideRepairSpotActor& A, const ALakesideRepairSpotActor& B)
				{
					return A.GetActorNameOrLabel() < B.GetActorNameOrLabel();
				});
				return Spots;
			};
			auto PierIntensity = [ByLabel](int32 Index) -> float
			{
				AActor* Lamp = ByLabel(*FString::Printf(TEXT("PierLamp_Light_%d"), Index));
				UPointLightComponent* Comp = Lamp ? Lamp->FindComponentByClass<UPointLightComponent>() : nullptr;
				return Comp ? Comp->Intensity : -1.0f;
			};
			auto LookAt = [PC, Pawn](const FVector& Target)
			{
				PC->SetControlRotation((Target - Pawn->GetActorLocation()).Rotation());
			};
			auto GroundZAt = [World, Pawn](float X, float Y) -> float
			{
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave1Ground), false, Pawn);
				FHitResult Hit;
				if (World->LineTraceSingleByChannel(Hit, FVector(X, Y, 4000.0f), FVector(X, Y, -4000.0f), ECC_WorldStatic, Q))
					return Hit.ImpactPoint.Z;
				return 0.0f;
			};
			auto PierViewpoint = [&]() -> bool
			{
				TArray<ALakesideRepairSpotActor*> Spots = PierSpots();
				if (Spots.Num() != 3) return false;
				// Stand on the pier south-east of the first lamp and look north-west
				// at its head: post, repair plank and lake behind.
				const FVector Spot = Spots[0]->GetActorLocation();
				const float PostX = Spot.X - 48.0f;
				const float PawnX = -2380.0f;
				const float PawnY = Spot.Y - 330.0f;
				Pawn->SetActorLocation(FVector(PawnX, PawnY, GroundZAt(PawnX, PawnY) + 175.0f), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(FVector(PostX, Spot.Y, Spot.Z + 145.0f));
				return true;
			};
			const FName PierId = TEXT("pier_lighting");
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				switch (ProbeStage)
				{
				case 0:
					HUD->CloseDevice();
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0, 0, 0));
					HUD->ToggleDevice(true);
					HUD->SetOsPage(0);
					Enter(); // Accept the shed job from the real mail input path.
					break;
				case 1:
					Reno->CompleteAllForPreview();
					for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) It->SetClearedInstant();
					for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) It->MarkInstalled(nullptr, true);
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (!It->ActorHasTag(TEXT("M3_Repair_PierLamp"))) { Reno->NotifyRepairCompleted(*It); break; }
					if (!Reno->AreShedErrandsDone() || !Reno->AreHomeErrandsDone()) return Fail(TEXT("first job gates after preview complete"));
					if (Reno->ArePierLampsRepaired() || Reno->GetPierLampRemainingCount() != 3) return Fail(TEXT("preview complete must not finish pier lamps"));
					Enter(); // Deliver the shed job.
					break;
				case 2:
					Enter(); // Accept the pier job from the mail page.
					break;
				case 3:
					HUD->SetOsPage(2);
					break;
				case 4:
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					if (!PierViewpoint()) return Fail(TEXT("pier viewpoint setup"));
					break;
				case 5:
				{
					TArray<ALakesideRepairSpotActor*> Spots = PierSpots();
					if (Spots.Num() != 3) return Fail(TEXT("pier spots missing"));
					for (ALakesideRepairSpotActor* Spot : Spots) Spot->SetRepairedInstant(true);
					Reno->NotifyRepairCompleted(Spots[0]);
					break;
				}
				case 6:
					if (!PierViewpoint()) return Fail(TEXT("pier viewpoint setup"));
					break;
				case 7:
					Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(0, 0, 0));
					HUD->ToggleDevice(true);
					HUD->SetOsPage(0);
					Enter(); // Deliver the pier job from the mail page.
					break;
				case 8:
				{
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					TArray<ALakesideRepairSpotActor*> Spots = PierSpots();
					if (Spots.Num() != 3) return Fail(TEXT("pier dusk viewpoint setup"));
					const FVector Spot = Spots[1]->GetActorLocation();
					const float PostX = Spot.X + 48.0f;
					const float PawnX = -2600.0f;
					const float PawnY = Spot.Y - 230.0f;
					Pawn->SetActorLocation(FVector(PawnX, PawnY, GroundZAt(PawnX, PawnY) + 170.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(PostX, Spot.Y, Spot.Z + 145.0f));
					break;
				}
				case 9:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					AActor* Deck = ByLabel(TEXT("EastRidge_Platform_Deck"));
					if (!Deck) return Fail(TEXT("overlook deck missing"));
					FVector Origin, Extent;
					Deck->GetActorBounds(false, Origin, Extent);
					Pawn->SetActorLocation(FVector(Origin.X - Extent.X + 90.0, Origin.Y + Extent.Y - 90.0, Origin.Z + Extent.Z + 92.0), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(-2400.0, 2600.0, 150.0));
					break;
				}
				case 10:
				{
					AActor* House = ByLabel(TEXT("MintPavilion_Bench"));
					if (!House) House = ByLabel(TEXT("LakeHouse2_DeckWest"));
					if (!House) return Fail(TEXT("far house missing"));
					FVector Origin, Extent;
					House->GetActorBounds(false, Origin, Extent);
					Pawn->SetActorLocation(FVector(Origin.X - 1100.0, Origin.Y - 1100.0, Origin.Z + 250.0), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(Origin.X, Origin.Y, Origin.Z + 150.0));
					break;
				}
				case 11:
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					Save->SetPierLit(false, false);
					Save->SetCommissionRecordById(PierId, ELakesideCommissionState::NotAccepted, 0, 0, false);
					Save->SetBalance(1, false);
					if (!Save->LoadFromDisk()) return Fail(TEXT("reload scratch save"));
					Save->ApplyPierLightingState();
					if (!PierViewpoint()) return Fail(TEXT("pier viewpoint setup"));
					break;
				case 12:
					break; // Let the final screenshot land before exiting.
				default: return Fail(TEXT("invalid stage"));
				}
			}
			if (ProbeStage == 3 && ProbeFrame == 8)
			{
				ScrollProbe = StaticCastSharedPtr<SScrollBox>(FindSlateType(HUD->GetRootWidget(), TEXT("SScrollBox")));
				if (ScrollProbe.IsValid())
				{
					const auto Geo = ScrollProbe->GetCachedGeometry();
					PendingClickPos = Geo.LocalToAbsolute(Geo.GetLocalSize() * 0.5f);
					SlateWheel(PendingClickPos, -100.0f);
				}
			}
			if (Age - RenoStageAt < 1.0f) return true;
			switch (ProbeStage)
			{
			case 0:
				if (!Commission->IsAccepted() || Save->GetBalance() != 160 ||
					Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::NotAccepted)
					return Fail(TEXT("stage0 accept"));
				break;
			case 1:
				if (!Commission->IsDelivered() || Commission->GetLastBasePayout() != 1200 ||
					Commission->GetLastBonusPayout() != 300 || Save->GetBalance() != 1660 ||
					Save->GetToolLevel() != 2 || !Save->IsBeaconLit() || Save->IsPierLit() ||
					Reno->ArePierLampsRepaired() || !Reno->AreHomeErrandsDone() || !Reno->AreShedErrandsDone())
					return Fail(TEXT("stage1 first delivery"));
				break;
			case 2:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Accepted)
					return Fail(TEXT("stage2 pier accept"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 3:
			{
				const TArray<FLakesideFurnitureItem>& Catalog = Reno->GetFurnitureCatalog();
				int32 SofaPrice = 0;
				for (const FLakesideFurnitureItem& Item : Catalog)
					if (Item.Id == TEXT("Sofa_ThreeSeat")) SofaPrice = Item.Price;
				UE_LOG(LogLakeside, Display, TEXT("Wave1QA catalog count=%d sofaPrice=%d"), Catalog.Num(), SofaPrice);
				if (Catalog.Num() != 15 || SofaPrice != 1380) return Fail(TEXT("stage3 catalog"));
				if (!ScrollProbe.IsValid() || ScrollProbe->GetScrollOffset() <= 2.0f) return Fail(TEXT("stage3 shop scroll"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			}
			case 4:
				for (int32 i = 0; i < 3; ++i)
					if (PierIntensity(i) != 0.0f) return Fail(TEXT("stage4 pier lights must start dark"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 5:
				if (!Reno->ArePierLampsRepaired() || Reno->GetPierLampRemainingCount() != 0 ||
					Reno->GetPierLampTotalCount() != 3)
					return Fail(TEXT("stage5 pier repairs"));
				break;
			case 6:
				for (int32 i = 0; i < 3; ++i)
					if (PierIntensity(i) != 0.0f) return Fail(TEXT("stage6 lights wait for delivery"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 7:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(PierId) != 650 || Commission->GetLastBasePayout() != 1200 ||
					Save->GetBalance() != 2310 || !Save->IsPierLit())
					return Fail(TEXT("stage7 pier delivery"));
				for (int32 i = 0; i < 3; ++i)
					if (PierIntensity(i) <= 0.0f) return Fail(TEXT("stage7 pier lights on"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 8:
				for (int32 i = 0; i < 3; ++i)
					if (PierIntensity(i) <= 0.0f) return Fail(TEXT("stage8 pier lights on at dusk"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 9:
			{
				AActor* Deck = ByLabel(TEXT("EastRidge_Platform_Deck"));
				FVector Origin, Extent;
				Deck->GetActorBounds(false, Origin, Extent);
				const float DeckTop = Origin.Z + Extent.Z;
				if (FMath::Abs(Pawn->GetActorLocation().Z - DeckTop) > 130.0 ||
					!Pawn->GetCharacterMovement()->IsMovingOnGround())
					return Fail(TEXT("stage9 overlook grounded"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			}
			case 10:
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 11:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
					!Save->IsPierLit() || Save->GetBalance() != 2310 || !Reno->ArePierLampsRepaired())
					return Fail(TEXT("stage11 reload restore"));
				for (int32 i = 0; i < 3; ++i)
					if (PierIntensity(i) <= 0.0f) return Fail(TEXT("stage11 pier lights relit"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 12:
				break;
			}
			UE_LOG(LogLakeside, Display, TEXT("Wave1QA stage=%d ok pier=%d balance=%d next=%s"), ProbeStage,
				(int32)Commission->GetCommissionStateById(PierId), Save->GetBalance(), *HUD->GetCommissionNextAction(true));
			ProbeFrame = 0;
			if (++ProbeStage == 13)
			{
				UE_LOG(LogLakeside, Display, TEXT("Wave1QA completed pier650 catalog15 overlook pavilion"));
				FPlatformMisc::RequestExit(false, TEXT("Wave1QA.Done")); return false;
			}
			return true;
		}

		bool TickWave2Shot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (!PC || !Pawn || !PC->GetWorld()) return false;
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>();
			auto Fail = [this](const TCHAR* Reason)
			{
				UE_LOG(LogLakeside, Error, TEXT("Wave2QA failed stage=%d reason=%s"), ProbeStage, Reason);
				FPlatformMisc::RequestExit(false, TEXT("Wave2QA.Failed")); return false;
			};
			if (!HUD || !TimeSub) return Fail(TEXT("missing subsystem"));
			auto ByLabel = [World](const TCHAR* Label) -> AActor*
			{
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel() == Label) return *It;
				return nullptr;
			};
			auto CountPrefix = [World](const TCHAR* Prefix) -> int32
			{
				int32 Count = 0;
				const FString P(Prefix);
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel().StartsWith(P)) ++Count;
				return Count;
			};
			auto VegInstances = [World]() -> int32
			{
				int32 Total = 0;
				for (TActorIterator<AActor> It(World); It; ++It)
				{
					if (!It->GetActorNameOrLabel().StartsWith(TEXT("EastRidgeVeg_"))) continue;
					if (UInstancedStaticMeshComponent* ISM = It->FindComponentByClass<UInstancedStaticMeshComponent>())
						Total += ISM->GetInstanceCount();
				}
				return Total;
			};
			auto RectIntensity = [ByLabel](const TCHAR* Label) -> float
			{
				AActor* Lamp = ByLabel(Label);
				URectLightComponent* Comp = Lamp ? Lamp->FindComponentByClass<URectLightComponent>() : nullptr;
				return Comp ? Comp->Intensity : -1.0f;
			};
			auto LookAt = [PC, Pawn](const FVector& Target)
			{
				PC->SetControlRotation((Target - Pawn->GetActorLocation()).Rotation());
			};
			auto GroundZAt = [World, Pawn](float X, float Y) -> float
			{
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave2Ground), false, Pawn);
				FHitResult Hit;
				if (World->LineTraceSingleByChannel(Hit, FVector(X, Y, 4000.0f), FVector(X, Y, -4000.0f), ECC_WorldStatic, Q))
					return Hit.ImpactPoint.Z;
				return 0.0f;
			};
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				switch (ProbeStage)
				{
				case 0:
				{
					HUD->CloseDevice();
					const int32 HouseCount = CountPrefix(TEXT("LakeHouse2_"));
					const int32 MintCount = CountPrefix(TEXT("MintPavilion_"));
					const int32 NorthStones = CountPrefix(TEXT("NorthTrail_Stone_"));
					const int32 VegCount = VegInstances();
					UE_LOG(LogLakeside, Display, TEXT("Wave2QA counts house=%d mint=%d northStones=%d veg=%d rectHouse=%.2f rectShed=%.2f"),
						HouseCount, MintCount, NorthStones, VegCount,
						RectIntensity(TEXT("LakeHouse2_LightRect")), RectIntensity(TEXT("ShedRear_RectLight")));
					if (HouseCount < 50 || MintCount != 0 || NorthStones < 40 || VegCount < 400)
						return Fail(TEXT("wave2 counts"));
					if (!ByLabel(TEXT("Shed_BackWin_Glass")) || ByLabel(TEXT("Shed_WallBack")))
						return Fail(TEXT("shed rear window missing"));
					if (RectIntensity(TEXT("LakeHouse2_LightRect")) <= 0.0f || RectIntensity(TEXT("ShedRear_RectLight")) <= 0.0f)
						return Fail(TEXT("warm rect lights dark"));
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					AActor* Glass = ByLabel(TEXT("LakeHouse2_MainGlass_1"));
					if (!Glass) return Fail(TEXT("house glass missing"));
					FVector Origin, Extent;
					Glass->GetActorBounds(false, Origin, Extent);
					const float PawnX = Origin.X - 1250.0f;
					const float PawnY = Origin.Y - 450.0f;
					Pawn->SetActorLocation(FVector(PawnX, PawnY, GroundZAt(PawnX, PawnY) + 200.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(Origin.X, Origin.Y + 120.0f, Origin.Z + 30.0f));
					break;
				}
				case 1:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					AActor* Glass = ByLabel(TEXT("Shed_BackWin_Glass"));
					if (!Glass) return Fail(TEXT("shed glass missing"));
					const FVector Win = Glass->GetActorLocation();
					const float PawnY = Win.Y + 760.0f;
					Pawn->SetActorLocation(FVector(Win.X, PawnY, GroundZAt(Win.X, PawnY) + 175.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(Win);
					break;
				}
				case 2:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					AActor* Deck = ByLabel(TEXT("EastRidge_Platform_Deck"));
					if (!Deck) return Fail(TEXT("overlook deck missing"));
					FVector Origin, Extent;
					Deck->GetActorBounds(false, Origin, Extent);
					Wave2DeckTop = Origin.Z + Extent.Z;
					Pawn->SetActorLocation(FVector(Origin.X - Extent.X + 90.0, Origin.Y + Extent.Y - 90.0, Origin.Z + Extent.Z + 92.0), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(-2400.0, 2600.0, 150.0));
					break;
				}
				case 3:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					AActor* Deck = ByLabel(TEXT("EastRidge_Platform_Deck"));
					AActor* House = ByLabel(TEXT("LakeHouse2_DeckWest"));
					if (!Deck || !House) return Fail(TEXT("north trail view anchors missing"));
					FVector Origin, Extent;
					Deck->GetActorBounds(false, Origin, Extent);
					Wave2DeckTop = Origin.Z + Extent.Z;
					Pawn->SetActorLocation(FVector(Origin.X, Origin.Y + Extent.Y - 90.0, Origin.Z + Extent.Z + 92.0), false, nullptr, ETeleportType::TeleportPhysics);
					FVector HouseOrigin, HouseExtent;
					House->GetActorBounds(false, HouseOrigin, HouseExtent);
					LookAt(FVector(HouseOrigin.X, HouseOrigin.Y, HouseOrigin.Z + 180.0f));
					break;
				}
				case 4:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Day);
					AActor* Terrace = ByLabel(TEXT("NorthRest_Terrace"));
					if (!Terrace) return Fail(TEXT("rest terrace missing"));
					FVector Origin, Extent;
					Terrace->GetActorBounds(false, Origin, Extent);
					Wave2TerraceTop = Origin.Z + Extent.Z;
					Pawn->SetActorLocation(FVector(Origin.X + 300.0, Origin.Y, GroundZAt(Origin.X + 300.0, Origin.Y) + 180.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(-1800.0, 6400.0, 200.0));
					break;
				}
				case 5:
					break;
				default: return Fail(TEXT("invalid stage"));
				}
			}
			if (Age - RenoStageAt < 1.0f) return true;
			switch (ProbeStage)
			{
			case 0:
			case 1:
				FScreenshotRequest::RequestScreenshot(true);
				break;
			case 2:
			case 3:
			{
				const UCharacterMovementComponent* Move = Pawn->GetCharacterMovement();
				if (Wave2DeckTop < 0.0f || !Move ||
					FMath::Abs(Pawn->GetActorLocation().Z - Wave2DeckTop) > 130.0 ||
					!Move->IsMovingOnGround())
					return Fail(TEXT("overlook grounded"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			}
			case 4:
			{
				const UCharacterMovementComponent* Move = Pawn->GetCharacterMovement();
				if (Wave2TerraceTop < 0.0f || !Move ||
					FMath::Abs(Pawn->GetActorLocation().Z - Wave2TerraceTop) > 130.0 ||
					!Move->IsMovingOnGround())
					return Fail(TEXT("rest terrace grounded"));
				FScreenshotRequest::RequestScreenshot(true);
				break;
			}
			case 5:
				break;
			}
			UE_LOG(LogLakeside, Display, TEXT("Wave2QA stage=%d ok"), ProbeStage);
			ProbeFrame = 0;
			if (++ProbeStage == 6)
			{
				UE_LOG(LogLakeside, Display, TEXT("Wave2QA completed house shedrear veg north"));
				FPlatformMisc::RequestExit(false, TEXT("Wave2QA.Done")); return false;
			}
			return true;
		}

		void MoveWave3Shots()
		{
			const FString SrcDir = FPaths::ProjectSavedDir() / TEXT("Screenshots/WindowsEditor");
			const FString DstDir = FPaths::ProjectSavedDir() / TEXT("Wave3Shots");
			IFileManager& FM = IFileManager::Get();
			FM.MakeDirectory(*DstDir, true);
			const TCHAR* Names[] = {
				TEXT("w3_01_lh2_before_far"), TEXT("w3_02_ui_commission"),
				TEXT("w3_03_lh2_after_far"), TEXT("w3_04_lh2_interior"),
				TEXT("w3_05_furniture_new"), TEXT("w3_06_waterdeck_view"),
				TEXT("w3_07_loop_trail"), TEXT("w3_08_reload_verify")};
			for (const TCHAR* Name : Names)
			{
				const FString Src = SrcDir / (FString(Name) + TEXT(".png"));
				const FString Dst = DstDir / (FString(Name) + TEXT(".png"));
				if (FM.FileExists(*Src))
				{
					FM.Move(*Dst, *Src, true, false);
				}
			}
		}

		bool TickWave3Shot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (!PC || !Pawn || !PC->GetWorld()) return false;
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto* Wallet = World->GetSubsystem<ULakesideWalletSubsystem>();
			auto* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>();
			auto* Place = Pawn->GetPlacementComponent();
			auto Fail = [this](const TCHAR* Reason)
			{
				UE_LOG(LogLakeside, Error, TEXT("Wave3QA failed stage=%d reason=%s"), ProbeStage, Reason);
				FPlatformMisc::RequestExit(false, TEXT("Wave3QA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Wallet || !TimeSub || !Place) return Fail(TEXT("missing subsystem"));
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto TapKey = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			auto Enter = [&TapKey]() { TapKey(EKeys::Enter); };
			auto ByLabel = [World](const TCHAR* Label) -> AActor*
			{
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel() == Label) return *It;
				return nullptr;
			};
			auto LightIntensity = [ByLabel](const TCHAR* Label) -> float
			{
				AActor* Lamp = ByLabel(Label);
				if (!Lamp) return -1.0f;
				if (URectLightComponent* Rect = Lamp->FindComponentByClass<URectLightComponent>()) return Rect->Intensity;
				if (UPointLightComponent* Point = Lamp->FindComponentByClass<UPointLightComponent>()) return Point->Intensity;
				return -1.0f;
			};
			auto LookAt = [PC, Pawn](const FVector& Target)
			{
				// Tool and interact traces start at the camera, so aim from
				// the camera (pawn-origin aim misses by the eye offset).
				const FVector Eye = Pawn->GetFirstPersonCamera() ? Pawn->GetFirstPersonCamera()->GetComponentLocation() : Pawn->GetActorLocation();
				PC->SetControlRotation((Target - Eye).Rotation());
			};
			auto GroundZAt = [World, Pawn](float X, float Y) -> float
			{
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3Ground), false, Pawn);
				FHitResult Hit;
				if (World->LineTraceSingleByChannel(Hit, FVector(X, Y, 4000.0f), FVector(X, Y, -4000.0f), ECC_WorldStatic, Q))
					return Hit.ImpactPoint.Z;
				return 0.0f;
			};
			auto StandNear = [&Pawn, &LookAt, &GroundZAt](AActor* Anchor, float Distance, float ZAbove = 95.0f)
			{
				FVector Dir = Anchor->GetActorLocation() - FVector(-4200.0, 1900.0, Anchor->GetActorLocation().Z);
				Dir.Z = 0.0f;
				Dir = Dir.GetSafeNormal();
				if (Dir.IsNearlyZero()) Dir = FVector(1.0f, 0.0f, 0.0f);
				const FVector Spot = Anchor->GetActorLocation() + Dir * Distance;
				Pawn->SetActorLocation(FVector(Spot.X, Spot.Y, GroundZAt(Spot.X, Spot.Y) + ZAbove), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Anchor->GetActorLocation());
			};
			// Interior stance north-west of the anchor: the room-side view of
			// the hearth, dirt and switch (east side is the iron firebox front
			// and the east wall, both blocking the tool trace).
			auto StandNorthWestOf = [&Pawn, &LookAt, &World](AActor* Anchor, float Distance, float ZAbove = 95.0f)
			{
				const FVector Spot = Anchor->GetActorLocation() + FVector(-Distance, Distance, 0.0f).GetSafeNormal() * Distance;
				// Interior stance: trace from just above the anchor so the
				// house roof (the first hit from +4000, and a hit at the trace
				// start when starting inside the roof slab) is not the ground.
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3GroundIn), false, Pawn);
				FHitResult Hit;
				float GroundZ = Anchor->GetActorLocation().Z - ZAbove;
				if (World->LineTraceSingleByChannel(Hit, FVector(Spot.X, Spot.Y, Anchor->GetActorLocation().Z + 60.0f), FVector(Spot.X, Spot.Y, -4000.0f), ECC_WorldStatic, Q))
					GroundZ = Hit.ImpactPoint.Z;
				Pawn->SetActorLocation(FVector(Spot.X, Spot.Y, GroundZ + ZAbove), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Anchor->GetActorLocation());
			};
			auto PrintLightState = [&LightIntensity, Save](const TCHAR* Tag)
			{
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA lights %s lit=%d Rect=%.2f Pendant=%.2f Fire=%.2f Deck0=%.2f Deck1=%.2f Reading=%.2f"),
					Tag, Save->IsLakeHouse2Lit() ? 1 : 0,
					LightIntensity(TEXT("LakeHouse2_LightRect")),
					LightIntensity(TEXT("LakeHouse2_LightPendant")),
					LightIntensity(TEXT("LakeHouse2_LightFire")),
					LightIntensity(TEXT("LakeHouse2_DeckLight_0")),
					LightIntensity(TEXT("LakeHouse2_DeckLight_1")),
					LightIntensity(TEXT("LakeHouse2_LightReading")));
			};
			auto FarViewLH2 = [&]()
			{
				AActor* Anchor = ByLabel(TEXT("LakeHouse2_LightRect"));
				if (!Anchor) Anchor = ByLabel(TEXT("LakeHouse2_DeckWest"));
				if (!Anchor) return false;
				AActor* Glass = ByLabel(TEXT("LakeHouse2_DeckWest"));
				FVector Origin, Extent;
				Anchor->GetActorBounds(false, Origin, Extent);
				FVector Target = FVector(Origin.X, Origin.Y, Origin.Z + 60.0f);
				if (Glass)
				{
					FVector GOrigin, GExtent;
					Glass->GetActorBounds(false, GOrigin, GExtent);
					Target = FVector(GOrigin.X, GOrigin.Y, GOrigin.Z + 40.0f);
				}
				// West-side viewpoints looking east at the glass wall and deck
				// lights. Accept the first candidate whose sight line to the
				// glass is not blocked by foliage (first hit is the house
				// itself, or nothing within reach of the target).
				const FVector Candidates[] = {
					FVector(2800.0f, 3800.0f, 0.0f), FVector(2500.0f, 3400.0f, 0.0f),
					FVector(2500.0f, 4200.0f, 0.0f), FVector(2100.0f, 3800.0f, 0.0f),
					FVector(2900.0f, 3000.0f, 0.0f), FVector(2900.0f, 4600.0f, 0.0f),
					FVector(1800.0f, 3600.0f, 0.0f), FVector(1800.0f, 4400.0f, 0.0f),
					FVector(3300.0f, 2600.0f, 0.0f), FVector(3300.0f, 5000.0f, 0.0f)};
				FVector ChosenEye = FVector::ZeroVector;
				bool bChosen = false;
				for (const FVector& Cand : Candidates)
				{
					const float EyeZ = FMath::Max(GroundZAt(Cand.X, Cand.Y) + 260.0f, Origin.Z + 40.0f);
					const FVector Eye(Cand.X, Cand.Y, EyeZ);
					const float Dist = FVector::Dist(Eye, Target);
					FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3FarView), false, Pawn);
					FHitResult Hit;
					const bool bHit = World->LineTraceSingleByChannel(Hit, Eye, Target, ECC_Visibility, Q);
					const FString HitLabel = bHit && Hit.GetActor() ? Hit.GetActor()->GetActorNameOrLabel() : TEXT("None");
					const bool bClear = !bHit || Hit.Distance > Dist - 100.0f || HitLabel.StartsWith(TEXT("LakeHouse2_"));
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA farview cand=%s eye=%s hit=%d actor=%s dist=%.0f clear=%d"),
						*Cand.ToString(), *Eye.ToString(), bHit ? 1 : 0, *HitLabel, bHit ? Hit.Distance : -1.0f, bClear ? 1 : 0);
					if (bClear && (!bHit || Hit.Distance > 200.0f))
					{
						ChosenEye = Eye;
						bChosen = true;
						break;
					}
					if (!bChosen)
					{
						ChosenEye = Eye;
						bChosen = true; // fallback: first candidate stands if none is clear
					}
				}
				Pawn->SetActorLocation(FVector(ChosenEye.X, ChosenEye.Y, ChosenEye.Z - 78.0f), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Target);
				return true;
			};
			auto ComputerSetup = [&]()
			{
				Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(FRotator(0, 0, 0));
				// ToggleDevice flips state: close first so a device left open
				// by an earlier stage reopens instead of closing on us.
				HUD->CloseDevice();
				HUD->ToggleDevice(true);
				HUD->SetOsPage(0);
			};
			auto FindRepairSpot = [ByLabel]() -> ALakesideRepairSpotActor*
			{
				return Cast<ALakesideRepairSpotActor>(ByLabel(TEXT("M3_Repair_LakeHouse2_Hearth")));
			};
			auto FindDirt = [ByLabel]() -> ALakesideDirtActor*
			{
				return Cast<ALakesideDirtActor>(ByLabel(TEXT("M3_Dirt_LakeHouse2_Floor")));
			};
			auto FindLightSwitch = [ByLabel]() -> ALakesideLightActor*
			{
				return Cast<ALakesideLightActor>(ByLabel(TEXT("M3_Light_LakeHouse2_Switch")));
			};
			auto CatalogItem = [Reno](const TCHAR* Id) -> const FLakesideFurnitureItem*
			{
				for (const FLakesideFurnitureItem& Item : Reno->GetFurnitureCatalog())
					if (Item.Id == Id) return &Item;
				return nullptr;
			};
			auto SelectCatalog = [Place, Reno](const TCHAR* Id) -> bool
			{
				for (int32 i = 0; i < Reno->GetFurnitureCatalog().Num(); ++i)
				{
					if (Place->GetCurrentItem().Id == Id) return true;
					Place->CycleItem(1);
				}
				return Place->GetCurrentItem().Id == Id;
			};
			// Candidate spots grow out of the proven FurnitureQA placement
			// point (pawn -570,100,124 aiming at -570,350,36 on Lodge_Floor).
			// Each try index walks a small grid around that point, so a
			// blocked first spot just moves on to the next candidate.
			auto FloorSpot = [&](int32 TryIndex) -> bool
			{
				if (!ByLabel(TEXT("Lodge_Floor"))) return false;
				const float DX = (TryIndex % 3 - 1) * 220.0f;
				const float DY = ((TryIndex / 3) - 2) * 260.0f;
				const FVector Target(-570.0f + DX, 350.0f + DY, 36.0f);
				Pawn->SetActorLocation(FVector(Target.X, Target.Y - 250.0f, 124.0f), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Target);
				return true;
			};
			auto CountRecords = [Save](const TCHAR* Id) -> int32
			{
				int32 Count = 0;
				for (const FLakesideSavedFurniture& Record : Save->GetFurnitureRecords())
					if (Record.Id == Id) ++Count;
				return Count;
			};
			auto FindPlaced = [World](const TCHAR* Id) -> ALakesidePlacedFurnitureActor*
			{
				ALakesidePlacedFurnitureActor* Found = nullptr;
				for (TActorIterator<ALakesidePlacedFurnitureActor> It(World); It; ++It)
					if (It->GetFurnitureId() == Id) Found = *It;
				return Found;
			};
			auto Shot = [](const TCHAR* Name) { FScreenshotRequest::RequestScreenshot(FString(Name), true, false); };
			const FName LakeId = TEXT("lakehouse2_warm_lights");
			const FName PierId = TEXT("pier_lighting");

			// Second launch on the same isolated slot: prove disk state reapplied.
			if (bWave3VerifyReload)
			{
				if (ProbeFrame++ == 0)
				{
					RenoStageAt = Age;
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewLH2()) return Fail(TEXT("reload far view"));
				}
				if (Age - RenoStageAt < 1.2f || FScreenshotRequest::IsScreenshotRequested()) return true;
				if (ProbeStage == 0)
				{
					Save->ApplyLakeHouse2LightingState();
					const float RectI = LightIntensity(TEXT("LakeHouse2_LightRect"));
					const float PendI = LightIntensity(TEXT("LakeHouse2_LightPendant"));
					const float FireI = LightIntensity(TEXT("LakeHouse2_LightFire"));
					const float DeckI = LightIntensity(TEXT("LakeHouse2_DeckLight_0"));
					if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
						Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Delivered ||
						!Save->IsLakeHouse2Lit() || !Save->IsPierLit() ||
						FMath::Abs(RectI - 9.0f) > 0.01f || FMath::Abs(PendI - 18.0f) > 0.01f ||
						FMath::Abs(FireI - 14.0f) > 0.01f || FMath::Abs(DeckI - 10.0f) > 0.01f)
						return Fail(TEXT("reload commission or lights"));
					const TCHAR* KeptIds[] = {TEXT("RockingChair"), TEXT("PicnicTable"), TEXT("CornerDesk_Study")};
					for (const TCHAR* Id : KeptIds)
					{
						ALakesidePlacedFurnitureActor* Placed = FindPlaced(Id);
						if (!Placed || CountRecords(Id) < 1)
							return Fail(TEXT("reload furniture missing"));
						FVector SavedLoc = FVector::ZeroVector;
						for (const FLakesideSavedFurniture& Record : Save->GetFurnitureRecords())
							if (Record.Id == Id) SavedLoc = Record.Location;
						if (FVector::Dist(Placed->GetActorLocation(), SavedLoc) > 2.0f)
							return Fail(TEXT("reload furniture moved"));
					}
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage=0 ok reload balance=%d lit=%d"), Save->GetBalance(), Save->IsLakeHouse2Lit() ? 1 : 0);
					Shot(TEXT("w3_08_reload_verify"));
					ProbeFrame = 0;
					++ProbeStage;
					return true;
				}
				MoveWave3Shots();
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA completed reload verified"));
				FPlatformMisc::RequestExit(false, TEXT("Wave3QA.Done"));
				return false;
			}

			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				switch (ProbeStage)
				{
				case 0:
				{
					HUD->CloseDevice();
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					Save->ApplyLakeHouse2LightingState();
					if (!FindRepairSpot() || !FindDirt() || !FindLightSwitch())
						return Fail(TEXT("wave3 anchors missing"));
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewLH2()) return Fail(TEXT("before far view"));
					break;
				}
				case 1:
					ComputerSetup();
					Enter();
					break;
				case 2:
					Reno->CompleteAllForPreview();
					for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) It->SetClearedInstant();
					for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) It->MarkInstalled(nullptr, true);
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (!It->ActorHasTag(TEXT("M3_Repair_PierLamp")) && !It->ActorHasTag(TEXT("M3_Repair_LakeHouse2"))) { Reno->NotifyRepairCompleted(*It); break; }
					Enter();
					break;
				case 3:
					Enter();
					break;
				case 4:
				{
					TArray<ALakesideRepairSpotActor*> Spots;
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M3_Repair_PierLamp"))) Spots.Add(*It);
					if (Spots.Num() == 0) return Fail(TEXT("pier spots missing"));
					for (ALakesideRepairSpotActor* Spot : Spots) Spot->SetRepairedInstant(true);
					Reno->NotifyRepairCompleted(Spots[0]);
					break;
				}
				case 5:
					ComputerSetup();
					Enter();
					break;
				case 6:
					Enter();
					break;
				case 7:
				{
					HUD->CloseDevice();
					ALakesideRepairSpotActor* Spot = FindRepairSpot();
					if (!Spot) return Fail(TEXT("repair spot missing"));
					StandNorthWestOf(Spot, 170.0f);
					LookAt(Spot->GetActorLocation() + FVector(0.0f, 0.0f, 5.0f));
					TapKey(EKeys::Three);
					Wave3Clicks = 0;
					break;
				}
				case 8:
				{
					ALakesideDirtActor* Dirt = FindDirt();
					if (!Dirt) return Fail(TEXT("dirt spot missing"));
					StandNorthWestOf(Dirt, 150.0f);
					LookAt(Dirt->GetActorLocation() + FVector(0.0f, 0.0f, 10.0f));
					TapKey(EKeys::Two);
					Key(EKeys::LeftMouseButton, IE_Pressed);
					break;
				}
				case 9:
				{
					ALakesideLightActor* Switch = FindLightSwitch();
					if (!Switch) return Fail(TEXT("light switch missing"));
					Wave3LightWasOn = Switch->IsLightOn();
					StandNorthWestOf(Switch, 170.0f);
					LookAt(Switch->GetActorLocation());
					Wave3Clicks = 0; // E is tapped below once the camera settles on the aim.
					break;
				}
				case 10:
					ComputerSetup();
					Enter();
					break;
				case 11:
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewLH2()) return Fail(TEXT("after far view"));
					break;
				case 12:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					AActor* Pendant = ByLabel(TEXT("LakeHouse2_LightPendant"));
					if (!Pendant) return Fail(TEXT("pendant anchor missing"));
					// Interior panorama from the south-west glass corner at
					// eye height (floor + ~155), looking north-east across
					// coffee table and pendant toward sofa and hearth.
					const FVector PawnXZ = Pendant->GetActorLocation() + FVector(-180.0f, -190.0f, 0.0f);
					FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3GroundIn12), false, Pawn);
					FHitResult Hit;
					float GroundZ = Pendant->GetActorLocation().Z - 240.0f;
					if (World->LineTraceSingleByChannel(Hit, FVector(PawnXZ.X, PawnXZ.Y, Pendant->GetActorLocation().Z + 60.0f), FVector(PawnXZ.X, PawnXZ.Y, -4000.0f), ECC_WorldStatic, Q))
						GroundZ = Hit.ImpactPoint.Z;
					Pawn->SetActorLocation(FVector(PawnXZ.X, PawnXZ.Y, GroundZ + 77.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(Pendant->GetActorLocation() + FVector(120.0f, 160.0f, -120.0f));
					Wave3Clicks = 0; // re-aimed below once the camera settles
					break;
				}
				case 13:
				case 14:
				case 15:
				case 16:
				case 17:
				{
					const TCHAR* Ids[] = {TEXT("RockingChair"), TEXT("PicnicTable"), TEXT("SideTable_Small"), TEXT("Fireplace_LogPile"), TEXT("CornerDesk_Study")};
					const int32 FurnitureIndex = ProbeStage - 13;
					const FLakesideFurnitureItem* Item = CatalogItem(Ids[FurnitureIndex]);
					if (!Item) return Fail(TEXT("new catalog item missing"));
					UStaticMesh* Mesh = LoadObject<UStaticMesh>(nullptr, *Item->MeshPath);
					if (!Mesh || Mesh->GetName().Contains(TEXT("Cube"))) return Fail(TEXT("new furniture mesh missing"));
					Wave3BalanceBefore = Save->GetBalance();
					if (!SelectCatalog(Ids[FurnitureIndex])) return Fail(TEXT("select new furniture"));
					Place->SetPlacementActive(true);
					Wave3TryIndex = 0;
					if (!FloorSpot(0)) return Fail(TEXT("floor spot missing"));
					break;
				}
				case 18:
					Wave3Clicks = 0;
					Wave3TryIndex = 0;
					Wave3KeepShotReady = false;
					Place->SetPlacementActive(true);
					if (!FloorSpot(0)) return Fail(TEXT("keep floor spot"));
					break;
				case 19:
				{
					Save->SetForceSaveFailureForTest(true);
					const int32 BalanceBefore = Save->GetBalance();
					const int32 PlacedBefore = Place->GetPlacedCount();
					const bool bSpend = Wallet->TrySpend(100);
					const bool bEarn = Wallet->TryEarn(100);
					bool bPlaced = true;
					if (SelectCatalog(TEXT("RockingChair")))
					{
						Place->SetPlacementActive(true);
						if (FloorSpot(0)) bPlaced = Place->TryPlaceCurrentItem();
						Place->SetPlacementActive(false);
					}
					const bool bRollbackOk = !bSpend && !bEarn && !bPlaced &&
						Save->GetBalance() == BalanceBefore && Place->GetPlacedCount() == PlacedBefore &&
						Commission->GetCommissionStateById(LakeId) == ELakesideCommissionState::Delivered && Save->IsLakeHouse2Lit();
					Save->SetForceSaveFailureForTest(false);
					const bool bSaveAgain = Save->SaveToDisk();
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA rollback spend=%d earn=%d placed=%d balance=%d placedCount=%d saveAgain=%d"),
						bSpend ? 1 : 0, bEarn ? 1 : 0, bPlaced ? 1 : 0, Save->GetBalance(), Place->GetPlacedCount(), bSaveAgain ? 1 : 0);
					if (!bRollbackOk || !bSaveAgain) return Fail(TEXT("rollback check"));
					break;
				}
				case 20:
				{
					AActor* Deck = ByLabel(TEXT("WaterDeck_Platform"));
					if (!Deck) return Fail(TEXT("water deck missing"));
					FVector Origin, Extent;
					Deck->GetActorBounds(false, Origin, Extent);
					Pawn->SetActorLocation(FVector(Origin.X, Origin.Y, Origin.Z + Extent.Z + 95.0f), false, nullptr, ETeleportType::TeleportPhysics);
					AActor* Anchor = ByLabel(TEXT("LakeHouse2_LightRect"));
					if (!Anchor) Anchor = ByLabel(TEXT("LakeHouse2_DeckWest"));
					if (!Anchor) return Fail(TEXT("water deck view anchor missing"));
					LookAt(Anchor->GetActorLocation());
					break;
				}
				case 21:
				{
					AActor* Deck = ByLabel(TEXT("WaterDeck_Platform"));
					if (!Deck) return Fail(TEXT("water deck missing"));
					// On the loop trail east of the deck, looking west along
					// the stones so tread, east steps and platform read in
					// one frame.
					const float CamX = Deck->GetActorLocation().X + 520.0f;
					const float CamY = Deck->GetActorLocation().Y + 430.0f;
					Pawn->SetActorLocation(FVector(CamX, CamY, GroundZAt(CamX, CamY) + 150.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(Deck->GetActorLocation() + FVector(0.0f, 0.0f, -30.0f));
					break;
				}
				case 22:
					break;
				default: return Fail(TEXT("invalid stage"));
				}
			}
			// Real hammer work: timed clicks on the focused spot, no instant complete.
			if (ProbeStage == 7)
			{
				ALakesideRepairSpotActor* Spot = FindRepairSpot();
				const float Elapsed = Age - RenoStageAt;
				if (Spot && Wave3Clicks < Spot->GetMaxHits() && Elapsed >= 0.4f + Wave3Clicks * 0.55f)
				{
					FHitResult AimHit;
					FCollisionQueryParams AimParams(SCENE_QUERY_STAT(Wave3Aim), false, Pawn);
					const FVector CamLoc = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const bool bAimHit = World->LineTraceSingleByChannel(AimHit, CamLoc, CamLoc + Pawn->GetFirstPersonCamera()->GetForwardVector() * 290.0f, ECC_Visibility, AimParams);
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage7 aim hit=%d actor=%s comp=%s dist=%.1f cam=%s spot=%s pawn=%s"),
						bAimHit ? 1 : 0,
						bAimHit && AimHit.GetActor() ? *AimHit.GetActor()->GetActorNameOrLabel() : TEXT("None"),
						bAimHit && AimHit.GetComponent() ? *AimHit.GetComponent()->GetName() : TEXT("None"),
						bAimHit ? AimHit.Distance : -1.0f,
						*CamLoc.ToString(), *Spot->GetActorLocation().ToString(), *Pawn->GetActorLocation().ToString());
					TapKey(EKeys::LeftMouseButton);
					++Wave3Clicks;
				}
				if (Elapsed < 3.2f) return true;
				if (!Spot || !Spot->IsRepaired() || !Reno->AreShedErrandsDone() || !Reno->AreHomeErrandsDone())
					return Fail(TEXT("lh2 repair real input"));
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage=7 ok clicks=%d"), Wave3Clicks);
				ProbeFrame = 0;
				++ProbeStage;
				return true;
			}
			// Real mop work: hold the scrub button until the stain progress ends.
			if (ProbeStage == 8)
			{
				if (Age - RenoStageAt < 5.0f) return true;
				Key(EKeys::LeftMouseButton, IE_Released);
				ALakesideDirtActor* Dirt = FindDirt();
				if (!Dirt || !Dirt->IsCleaned() || !Reno->AreLakeHouse2TargetsDone())
					return Fail(TEXT("lh2 dirt real input"));
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage=8 ok"));
				ProbeFrame = 0;
				RenoStageAt = Age;
				++ProbeStage;
				return true;
			}
			// Real switch press: wait for the camera to settle on the aim
			// before tapping E (an immediate tap traces the previous pitch).
			if (ProbeStage == 9 && Wave3Clicks == 0 && Age - RenoStageAt >= 0.4f)
			{
				ALakesideLightActor* Switch = FindLightSwitch();
				if (Switch)
				{
					LookAt(Switch->GetActorLocation());
					FHitResult AimHit;
					FCollisionQueryParams AimParams(SCENE_QUERY_STAT(Wave3Aim9), false, Pawn);
					const FVector CamLoc = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const bool bAimHit = World->LineTraceSingleByChannel(AimHit, CamLoc, CamLoc + Pawn->GetFirstPersonCamera()->GetForwardVector() * 300.0f, ECC_Visibility, AimParams);
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage9 aim hit=%d actor=%s dist=%.1f wasOn=%d"),
						bAimHit ? 1 : 0,
						bAimHit && AimHit.GetActor() ? *AimHit.GetActor()->GetActorNameOrLabel() : TEXT("None"),
						bAimHit ? AimHit.Distance : -1.0f, Wave3LightWasOn ? 1 : 0);
					TapKey(EKeys::E);
					Wave3Clicks = 1;
				}
			}
			// Interior panorama: re-aim once the camera settles, well before
			// the generic 1s screenshot point.
			if (ProbeStage == 12 && Wave3Clicks == 0 && Age - RenoStageAt >= 0.5f)
			{
				AActor* Pendant = ByLabel(TEXT("LakeHouse2_LightPendant"));
				if (Pendant)
				{
					LookAt(Pendant->GetActorLocation() + FVector(120.0f, 160.0f, -120.0f));
					Wave3Clicks = 1;
				}
			}
			// Furniture cycle: place and refund the new piece, walking the
			// candidate grid until a spot passes the real validity trace.
			if (ProbeStage >= 13 && ProbeStage <= 17)
			{
				if (Age - RenoStageAt < 0.35f) return true;
				const TCHAR* Ids[] = {TEXT("RockingChair"), TEXT("PicnicTable"), TEXT("SideTable_Small"), TEXT("Fireplace_LogPile"), TEXT("CornerDesk_Study")};
				const int32 FurnitureIndex = ProbeStage - 13;
				const FLakesideFurnitureItem* Item = CatalogItem(Ids[FurnitureIndex]);
				if (!Item) return Fail(TEXT("stage furniture catalog"));
				if (Place->TryPlaceCurrentItem())
				{
					if (Save->GetBalance() != Wave3BalanceBefore - Item->Price || CountRecords(Ids[FurnitureIndex]) < 1)
						return Fail(TEXT("stage furniture charge"));
					ALakesidePlacedFurnitureActor* Placed = FindPlaced(Ids[FurnitureIndex]);
					if (!Placed || !Place->RemoveFurniture(Placed)) return Fail(TEXT("stage furniture remove"));
					Place->SetPlacementActive(false);
					if (Save->GetBalance() != Wave3BalanceBefore || CountRecords(Ids[FurnitureIndex]) > 0)
						return Fail(TEXT("stage furniture refund"));
					UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage=%d ok furniture=%s"), ProbeStage, Ids[FurnitureIndex]);
					ProbeFrame = 0;
					Wave3TryIndex = 0;
					++ProbeStage;
					return true;
				}
				if (++Wave3TryIndex > 14) return Fail(TEXT("stage furniture place"));
				if (!FloorSpot(Wave3TryIndex)) return Fail(TEXT("stage furniture floor"));
				RenoStageAt = Age;
				return true;
			}
			// Keep three new pieces placed for the reload check, same grid walk.
			if (ProbeStage == 18 && !Wave3KeepShotReady)
			{
				const TCHAR* KeepIds[] = {TEXT("RockingChair"), TEXT("PicnicTable"), TEXT("CornerDesk_Study")};
				if (Age - RenoStageAt < 0.35f) return true;
				if (Wave3Clicks < 3)
				{
					if (!SelectCatalog(KeepIds[Wave3Clicks])) return Fail(TEXT("select keep furniture"));
					if (Place->TryPlaceCurrentItem())
					{
						++Wave3Clicks;
						Wave3TryIndex = 0;
						if (!FloorSpot(0)) return Fail(TEXT("keep floor spot"));
					}
					else
					{
						if (++Wave3TryIndex > 14) return Fail(TEXT("keep place failed"));
						if (!FloorSpot(Wave3TryIndex)) return Fail(TEXT("keep floor spot"));
					}
					RenoStageAt = Age;
					return true;
				}
				Place->SetPlacementActive(false);
				AActor* Table = FindPlaced(TEXT("PicnicTable"));
				if (Table)
				{
					const FVector Spot = Table->GetActorLocation();
					Pawn->SetActorLocation(FVector(Spot.X - 420.0f, Spot.Y - 320.0f, Spot.Z + 220.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(Spot + FVector(0.0f, 0.0f, 40.0f));
				}
				Wave3KeepShotReady = true;
				RenoStageAt = Age;
				return true;
			}
			if (ProbeStage == 22)
			{
				if (Age - RenoStageAt < 1.2f || FScreenshotRequest::IsScreenshotRequested()) return true;
				MoveWave3Shots();
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA completed warm980 catalog15 rollback trail"));
				FPlatformMisc::RequestExit(false, TEXT("Wave3QA.Done"));
				return false;
			}
			if (Age - RenoStageAt < 1.0f) return true;
			switch (ProbeStage)
			{
			case 0:
				if (FMath::Abs(LightIntensity(TEXT("LakeHouse2_LightRect")) - 0.8f) > 0.01f ||
					LightIntensity(TEXT("LakeHouse2_LightPendant")) != 0.0f ||
					FMath::Abs(LightIntensity(TEXT("LakeHouse2_LightFire")) - 1.5f) > 0.01f ||
					LightIntensity(TEXT("LakeHouse2_DeckLight_0")) != 0.0f)
					return Fail(TEXT("stage0 watch glow"));
				PrintLightState(TEXT("before"));
				Shot(TEXT("w3_01_lh2_before_far"));
				break;
			case 1:
				if (!Commission->IsAccepted() || Save->GetBalance() != 160) return Fail(TEXT("stage1 shed accept"));
				break;
			case 2:
				if (!Commission->IsDelivered() || Save->GetBalance() != 1660 ||
					Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::NotAccepted ||
					Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::NotAccepted ||
					Reno->AreLakeHouse2TargetsDone() || !Reno->AreShedErrandsDone() || !Reno->AreHomeErrandsDone())
					return Fail(TEXT("stage2 first delivery isolation"));
				break;
			case 3:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Accepted) return Fail(TEXT("stage3 pier accept"));
				break;
			case 4:
				if (!Reno->ArePierLampsRepaired()) return Fail(TEXT("stage4 pier repairs"));
				break;
			case 5:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(PierId) != 650 || Save->GetBalance() != 2310 || !Save->IsPierLit())
					return Fail(TEXT("stage5 pier delivery"));
				break;
			case 6:
				if (Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Accepted) return Fail(TEXT("stage6 lake accept"));
				Shot(TEXT("w3_02_ui_commission"));
				break;
			case 9:
			{
				ALakesideLightActor* Switch = FindLightSwitch();
				if (!Switch || Switch->IsLightOn() == Wave3LightWasOn) return Fail(TEXT("stage9 light switch real input"));
				break;
			}
			case 10:
				if (Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(LakeId) != 980 || Save->GetBalance() != 3290 || !Save->IsLakeHouse2Lit())
					return Fail(TEXT("stage10 lake delivery"));
				break;
			case 11:
				if (FMath::Abs(LightIntensity(TEXT("LakeHouse2_LightRect")) - 9.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("LakeHouse2_LightPendant")) - 18.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("LakeHouse2_LightFire")) - 14.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("LakeHouse2_DeckLight_0")) - 10.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("LakeHouse2_DeckLight_1")) - 10.0f) > 0.01f)
					return Fail(TEXT("stage11 warm lights"));
				PrintLightState(TEXT("after"));
				Shot(TEXT("w3_03_lh2_after_far"));
				break;
			case 12:
				if (LightIntensity(TEXT("LakeHouse2_LightRect")) <= 0.0f) return Fail(TEXT("stage12 interior lights"));
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage12 cam=%s pawn=%s rot=%s"), *Pawn->GetFirstPersonCamera()->GetComponentLocation().ToString(), *Pawn->GetActorLocation().ToString(), *PC->GetControlRotation().ToString());
				for (float YawDeg : {10.0f, 16.0f, 22.0f, 28.0f, 34.0f, 40.0f, 46.0f, 52.0f, 58.0f})
				{
					for (float PitchDeg : {-10.0f, -2.0f, 6.0f})
					{
						FHitResult Hit;
						FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3Slit), false, Pawn);
						const FVector Start = Pawn->GetFirstPersonCamera()->GetComponentLocation();
						const FVector Dir = FRotator(PitchDeg, YawDeg, 0.0f).Vector();
						const bool bHit = World->LineTraceSingleByChannel(Hit, Start, Start + Dir * 1600.0f, ECC_Visibility, Q);
						UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage12 slit yaw=%.0f pitch=%.0f hit=%d actor=%s point=%s dist=%.0f"), YawDeg, PitchDeg, bHit ? 1 : 0, bHit && Hit.GetActor() ? *Hit.GetActor()->GetActorNameOrLabel() : TEXT("None"), bHit ? *Hit.ImpactPoint.ToString() : TEXT("None"), bHit ? Hit.Distance : -1.0f);
					}
				}
				Shot(TEXT("w3_04_lh2_interior"));
				break;
			case 13:
			case 14:
			case 15:
			case 16:
			case 17:
			{
				const TCHAR* Ids[] = {TEXT("RockingChair"), TEXT("PicnicTable"), TEXT("SideTable_Small"), TEXT("Fireplace_LogPile"), TEXT("CornerDesk_Study")};
				const int32 FurnitureIndex = ProbeStage - 13;
				const FLakesideFurnitureItem* Item = CatalogItem(Ids[FurnitureIndex]);
				if (!Item) return Fail(TEXT("stage furniture catalog"));
				const int32 RecordsBefore = CountRecords(Ids[FurnitureIndex]);
				if (!Place->TryPlaceCurrentItem()) return Fail(TEXT("stage furniture place"));
				if (Save->GetBalance() != Wave3BalanceBefore - Item->Price || CountRecords(Ids[FurnitureIndex]) != RecordsBefore + 1)
					return Fail(TEXT("stage furniture charge"));
				ALakesidePlacedFurnitureActor* Placed = FindPlaced(Ids[FurnitureIndex]);
				if (!Placed || !Place->RemoveFurniture(Placed)) return Fail(TEXT("stage furniture remove"));
				Place->SetPlacementActive(false);
				if (Save->GetBalance() != Wave3BalanceBefore || CountRecords(Ids[FurnitureIndex]) != RecordsBefore)
					return Fail(TEXT("stage furniture refund"));
				break;
			}
			case 18:
				if (Reno->GetFurnitureCatalog().Num() != 15 || Save->GetBalance() != 1110 ||
					CountRecords(TEXT("RockingChair")) < 1 || CountRecords(TEXT("PicnicTable")) < 1 || CountRecords(TEXT("CornerDesk_Study")) < 1)
					return Fail(TEXT("stage18 kept furniture"));
				Shot(TEXT("w3_05_furniture_new"));
				break;
			case 19:
				break;
			case 20:
				Shot(TEXT("w3_06_waterdeck_view"));
				break;
			case 21:
			{
				int32 Sampled = 0;
				int32 Failures = 0;
				for (TActorIterator<AActor> It(World); It; ++It)
				{
					const FString Label = It->GetActorNameOrLabel();
					if (!Label.StartsWith(TEXT("LoopTrail_Stone_")) && !Label.StartsWith(TEXT("LoopTrail_Board_"))) continue;
					++Sampled;
					FVector Origin, Extent;
					It->GetActorBounds(false, Origin, Extent);
					// Grounded means a support surface directly below the
					// actor, not "topmost thing at this XZ": the loop passes
					// under the WaterDeck, shed eave and lodge roof by design,
					// and the first stone is set into the NorthRest terrace
					// slab (support surface ~14cm above the stone top).
					FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave3Trail), false, Pawn);
					Q.AddIgnoredActor(*It);
					const FVector Top = Origin + FVector(0.0f, 0.0f, Extent.Z + 20.0f);
					const FVector Bottom = Origin - FVector(0.0f, 0.0f, Extent.Z + 60.0f);
					FHitResult Hit;
					const bool bHit = World->LineTraceSingleByChannel(Hit, Top, Bottom, ECC_WorldStatic, Q);
					if (!bHit || Hit.ImpactPoint.Z > Origin.Z + Extent.Z + 25.0f)
					{
						if (Failures < 15)
							UE_LOG(LogLakeside, Warning, TEXT("Wave3QA trail fail label=%s origin=%s extent=%s hit=%d actor=%s point=%s"), *Label, *Origin.ToString(), *Extent.ToString(), bHit ? 1 : 0, bHit && Hit.GetActor() ? *Hit.GetActor()->GetActorNameOrLabel() : TEXT("None"), bHit ? *Hit.ImpactPoint.ToString() : TEXT("None"));
						++Failures;
					}
				}
				UE_LOG(LogLakeside, Display, TEXT("Wave3QA trail sampled=%d failures=%d"), Sampled, Failures);
				if (Sampled == 0 || Failures > 0) return Fail(TEXT("loop trail grounded"));
				Shot(TEXT("w3_07_loop_trail"));
				break;
			}
			case 22:
				break;
			}
			UE_LOG(LogLakeside, Display, TEXT("Wave3QA stage=%d ok balance=%d lake=%d lit=%d"), ProbeStage, Save->GetBalance(), (int32)Commission->GetCommissionStateById(LakeId), Save->IsLakeHouse2Lit() ? 1 : 0);
			ProbeFrame = 0;
			++ProbeStage;
			return true;
		}

		void MoveWave4Shots()
		{
			const FString SrcDir = FPaths::ProjectSavedDir() / TEXT("Screenshots/WindowsEditor");
			const FString DstDir = FPaths::ProjectSavedDir() / TEXT("Wave4Shots");
			IFileManager& FM = IFileManager::Get();
			FM.MakeDirectory(*DstDir, true);
			const TCHAR* Names[] = {
				TEXT("w4_01_studio_before_far"), TEXT("w4_02_ui_commission"),
				TEXT("w4_03_studio_after_far"), TEXT("w4_04_studio_interior"),
				TEXT("w4_05_furniture_new"), TEXT("w4_06_overlook_view"),
				TEXT("w4_07_west_trail"), TEXT("w4_08_reload_verify"),
				TEXT("w4_09_saves_page")};
			for (const TCHAR* Name : Names)
			{
				const FString Src = SrcDir / (FString(Name) + TEXT(".png"));
				const FString Dst = DstDir / (FString(Name) + TEXT(".png"));
				if (FM.FileExists(*Src))
				{
					FM.Move(*Dst, *Src, true, false);
				}
			}
		}

		bool TickWave4Shot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (!PC || !Pawn || !PC->GetWorld()) return false;
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto* Wallet = World->GetSubsystem<ULakesideWalletSubsystem>();
			auto* TimeSub = World->GetSubsystem<ULakesideTimeOfDaySubsystem>();
			auto* Place = Pawn->GetPlacementComponent();
			auto Fail = [this](const TCHAR* Reason)
			{
				UE_LOG(LogLakeside, Error, TEXT("Wave4QA failed stage=%d reason=%s"), ProbeStage, Reason);
				FPlatformMisc::RequestExit(false, TEXT("Wave4QA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Wallet || !TimeSub || !Place) return Fail(TEXT("missing subsystem"));
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto TapKey = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			auto Enter = [&TapKey]() { TapKey(EKeys::Enter); };
			auto ByLabel = [World](const TCHAR* Label) -> AActor*
			{
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel() == Label) return *It;
				return nullptr;
			};
			auto CountPrefix = [World](const TCHAR* Prefix) -> int32
			{
				int32 Count = 0;
				const FString P(Prefix);
				for (TActorIterator<AActor> It(World); It; ++It)
					if (It->GetActorNameOrLabel().StartsWith(P)) ++Count;
				return Count;
			};
			auto VegInstances = [World]() -> int32
			{
				int32 Total = 0;
				for (TActorIterator<AActor> It(World); It; ++It)
				{
					if (!It->GetActorNameOrLabel().StartsWith(TEXT("Wave4Veg_"))) continue;
					for (UInstancedStaticMeshComponent* Comp : TInlineComponentArray<UInstancedStaticMeshComponent*>(*It))
						Total += Comp->GetInstanceCount();
				}
				return Total;
			};
			auto LightIntensity = [ByLabel](const TCHAR* Label) -> float
			{
				AActor* Lamp = ByLabel(Label);
				if (!Lamp) return -1.0f;
				if (URectLightComponent* Rect = Lamp->FindComponentByClass<URectLightComponent>()) return Rect->Intensity;
				if (UPointLightComponent* Point = Lamp->FindComponentByClass<UPointLightComponent>()) return Point->Intensity;
				return -1.0f;
			};
			auto LookAt = [PC, Pawn](const FVector& Target)
			{
				const FVector Eye = Pawn->GetFirstPersonCamera() ? Pawn->GetFirstPersonCamera()->GetComponentLocation() : Pawn->GetActorLocation();
				PC->SetControlRotation((Target - Eye).Rotation());
			};
			auto GroundZAt = [World, Pawn](float X, float Y) -> float
			{
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave4Ground), false, Pawn);
				FHitResult Hit;
				if (World->LineTraceSingleByChannel(Hit, FVector(X, Y, 4000.0f), FVector(X, Y, -4000.0f), ECC_WorldStatic, Q))
					return Hit.ImpactPoint.Z;
				return 0.0f;
			};
			// Interior stance toward the studio centre: the room-side view of
			// the hearth, dirt and desk switch (the floor is found by a trace
			// from just above the anchor so the roof is not the ground).
			auto StandTowardStudio = [&Pawn, &LookAt, &World](AActor* Anchor, float Distance, float ZAbove = 95.0f)
			{
				FVector Dir = FVector(-7000.0, -2350.0, Anchor->GetActorLocation().Z) - Anchor->GetActorLocation();
				Dir.Z = 0.0f;
				Dir = Dir.GetSafeNormal();
				if (Dir.IsNearlyZero()) Dir = FVector(1.0f, 0.0f, 0.0f);
				const FVector Spot = Anchor->GetActorLocation() + Dir * Distance;
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave4GroundIn), false, Pawn);
				FHitResult Hit;
				float GroundZ = Anchor->GetActorLocation().Z - ZAbove;
				if (World->LineTraceSingleByChannel(Hit, FVector(Spot.X, Spot.Y, Anchor->GetActorLocation().Z + 60.0f), FVector(Spot.X, Spot.Y, -4000.0f), ECC_WorldStatic, Q))
					GroundZ = Hit.ImpactPoint.Z;
				Pawn->SetActorLocation(FVector(Spot.X, Spot.Y, GroundZ + ZAbove), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Anchor->GetActorLocation());
			};
			// LakeHouse2 interior stance (Wave 3 proven offsets).
			auto StandNorthWestOf = [&Pawn, &LookAt, &World](AActor* Anchor, float Distance, float ZAbove = 95.0f)
			{
				const FVector Spot = Anchor->GetActorLocation() + FVector(-Distance, Distance, 0.0f).GetSafeNormal() * Distance;
				FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave4GroundInNW), false, Pawn);
				FHitResult Hit;
				float GroundZ = Anchor->GetActorLocation().Z - ZAbove;
				if (World->LineTraceSingleByChannel(Hit, FVector(Spot.X, Spot.Y, Anchor->GetActorLocation().Z + 60.0f), FVector(Spot.X, Spot.Y, -4000.0f), ECC_WorldStatic, Q))
					GroundZ = Hit.ImpactPoint.Z;
				Pawn->SetActorLocation(FVector(Spot.X, Spot.Y, GroundZ + ZAbove), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Anchor->GetActorLocation());
			};
			auto StudioRot = [](float LX, float LY) -> FVector2D
			{
				const float A = FMath::DegreesToRadians(56.6f);
				const float C = FMath::Cos(A), S = FMath::Sin(A);
				return FVector2D(-7000.0f + LX * C - LY * S, -2350.0f + LX * S + LY * C);
			};
			auto FarViewStudio = [&]() -> bool
			{
				AActor* Glass = ByLabel(TEXT("WestStudio_MainGlass_1"));
				if (!Glass) return false;
				FVector GOrigin, GExtent;
				Glass->GetActorBounds(false, GOrigin, GExtent);
				const FVector Target = FVector(GOrigin.X, GOrigin.Y, GOrigin.Z + 40.0f);
				// Terrace viewpoints (local +X front) looking back at the
				// glass wall, guard lantern and deck lights. Accept the
				// first candidate whose sight line is not blocked.
				const FVector2D LocalCands[] = {
					FVector2D(560.0f, 0.0f), FVector2D(620.0f, -380.0f),
					FVector2D(620.0f, 380.0f), FVector2D(660.0f, -150.0f),
					FVector2D(660.0f, 150.0f)};
				FVector Chosen = FVector::ZeroVector;
				bool bChosen = false;
				for (const FVector2D& LC : LocalCands)
				{
					const FVector2D W = StudioRot(LC.X, LC.Y);
					const float GZ = GroundZAt(W.X, W.Y);
					const FVector Eye(W.X, W.Y, GZ + 175.0f);
					const float Dist = FVector::Dist(Eye, Target);
					FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave4FarView), false, Pawn);
					FHitResult Hit;
					const bool bHit = World->LineTraceSingleByChannel(Hit, Eye, Target, ECC_Visibility, Q);
					const FString HitLabel = bHit && Hit.GetActor() ? Hit.GetActor()->GetActorNameOrLabel() : TEXT("None");
					const bool bClear = !bHit || Hit.Distance > Dist - 100.0f || HitLabel.StartsWith(TEXT("WestStudio_"));
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA farview local=%s ground=%.0f hit=%d actor=%s dist=%.0f clear=%d"),
						*LC.ToString(), GZ, bHit ? 1 : 0, *HitLabel, bHit ? Hit.Distance : -1.0f, bClear ? 1 : 0);
					if (bClear && (!bHit || Hit.Distance > 200.0f))
					{
						Chosen = FVector(W.X, W.Y, GZ);
						bChosen = true;
						break;
					}
					if (!bChosen)
					{
						Chosen = FVector(W.X, W.Y, GZ);
						bChosen = true;
					}
				}
				Pawn->SetActorLocation(FVector(Chosen.X, Chosen.Y, Chosen.Z + 95.0f), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Target);
				return true;
			};
			auto ComputerSetup = [&]()
			{
				Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(FRotator(0, 0, 0));
				HUD->CloseDevice();
				HUD->ToggleDevice(true);
				HUD->SetOsPage(0);
			};
			auto FindLakeRepair = [ByLabel]() -> ALakesideRepairSpotActor*
			{
				return Cast<ALakesideRepairSpotActor>(ByLabel(TEXT("M3_Repair_LakeHouse2_Hearth")));
			};
			auto FindLakeDirt = [ByLabel]() -> ALakesideDirtActor*
			{
				return Cast<ALakesideDirtActor>(ByLabel(TEXT("M3_Dirt_LakeHouse2_Floor")));
			};
			auto FindWestRepair = [ByLabel]() -> ALakesideRepairSpotActor*
			{
				return Cast<ALakesideRepairSpotActor>(ByLabel(TEXT("M3_Repair_WestStudio_Hearth")));
			};
			auto FindWestDirt = [ByLabel]() -> ALakesideDirtActor*
			{
				return Cast<ALakesideDirtActor>(ByLabel(TEXT("M3_Dirt_WestStudio_Floor")));
			};
			auto FindWestSwitch = [ByLabel]() -> ALakesideLightActor*
			{
				return Cast<ALakesideLightActor>(ByLabel(TEXT("M3_Light_WestStudio_Desk")));
			};
			auto CatalogItem = [Reno](const TCHAR* Id) -> const FLakesideFurnitureItem*
			{
				for (const FLakesideFurnitureItem& Item : Reno->GetFurnitureCatalog())
					if (Item.Id == Id) return &Item;
				return nullptr;
			};
			auto SelectCatalog = [Place, Reno](const TCHAR* Id) -> bool
			{
				for (int32 i = 0; i < Reno->GetFurnitureCatalog().Num(); ++i)
				{
					if (Place->GetCurrentItem().Id == Id) return true;
					Place->CycleItem(1);
				}
				return Place->GetCurrentItem().Id == Id;
			};
			auto FloorSpot = [&](int32 TryIndex) -> bool
			{
				if (!ByLabel(TEXT("Lodge_Floor"))) return false;
				const float DX = (TryIndex % 3 - 1) * 220.0f;
				const float DY = ((TryIndex / 3) - 2) * 260.0f;
				const FVector Target(-570.0f + DX, 350.0f + DY, 36.0f);
				Pawn->SetActorLocation(FVector(Target.X, Target.Y - 250.0f, 124.0f), false, nullptr, ETeleportType::TeleportPhysics);
				LookAt(Target);
				return true;
			};
			auto CountRecords = [Save](const TCHAR* Id) -> int32
			{
				int32 Count = 0;
				for (const FLakesideSavedFurniture& Record : Save->GetFurnitureRecords())
					if (Record.Id == Id) ++Count;
				return Count;
			};
			auto FindPlaced = [World](const TCHAR* Id) -> ALakesidePlacedFurnitureActor*
			{
				ALakesidePlacedFurnitureActor* Found = nullptr;
				for (TActorIterator<ALakesidePlacedFurnitureActor> It(World); It; ++It)
					if (It->GetFurnitureId() == Id) Found = *It;
				return Found;
			};
			auto Shot = [](const TCHAR* Name) { FScreenshotRequest::RequestScreenshot(FString(Name), true, false); };
			const FName WestId = TEXT("west_studio_warm_lights");
			const FName LakeId = TEXT("lakehouse2_warm_lights");
			const FName PierId = TEXT("pier_lighting");

			// Second launch on the same isolated slot: prove disk state reapplied.
			if (bWave4VerifyReload)
			{
				if (ProbeFrame++ == 0)
				{
					RenoStageAt = Age;
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewStudio()) return Fail(TEXT("reload far view"));
				}
				if (Age - RenoStageAt < 1.2f || FScreenshotRequest::IsScreenshotRequested()) return true;
				if (ProbeStage == 0)
				{
					Save->ApplyWestStudioLightingState();
					const float RectI = LightIntensity(TEXT("WestStudio_LightRect"));
					const float PendI = LightIntensity(TEXT("WestStudio_LightPendant"));
					const float FireI = LightIntensity(TEXT("WestStudio_LightFire"));
					const float DeckI = LightIntensity(TEXT("WestStudio_DeckLight_0"));
					const float GuardI = LightIntensity(TEXT("WestStudio_GuardLight"));
					if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
						Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Delivered ||
						Commission->GetCommissionStateById(WestId) != ELakesideCommissionState::Delivered ||
						Commission->GetLastBasePayoutById(WestId) != 1150 ||
						Save->GetBalance() != 2920 ||
						!Save->IsWestStudioLit() || !Save->IsLakeHouse2Lit() || !Save->IsPierLit() ||
						FMath::Abs(RectI - 9.0f) > 0.01f || FMath::Abs(PendI - 18.0f) > 0.01f ||
						FMath::Abs(FireI - 14.0f) > 0.01f || FMath::Abs(DeckI - 10.0f) > 0.01f ||
						FMath::Abs(GuardI - 4.0f) > 0.01f)
						return Fail(TEXT("reload commission or lights"));
					const TCHAR* KeptIds[] = {TEXT("Sofa_Old"), TEXT("GardenGrill")};
					for (const TCHAR* Id : KeptIds)
					{
						ALakesidePlacedFurnitureActor* Placed = FindPlaced(Id);
						if (!Placed || CountRecords(Id) < 1)
							return Fail(TEXT("reload furniture missing"));
						FVector SavedLoc = FVector::ZeroVector;
						for (const FLakesideSavedFurniture& Record : Save->GetFurnitureRecords())
							if (Record.Id == Id) SavedLoc = Record.Location;
						if (FVector::Dist(Placed->GetActorLocation(), SavedLoc) > 2.0f)
							return Fail(TEXT("reload furniture moved"));
					}
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=0 ok reload balance=%d lit=%d"), Save->GetBalance(), Save->IsWestStudioLit() ? 1 : 0);
					Shot(TEXT("w4_08_reload_verify"));
					ProbeFrame = 0;
					++ProbeStage;
					return true;
				}
				MoveWave4Shots();
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA completed reload verified"));
				FPlatformMisc::RequestExit(false, TEXT("Wave4QA.Done"));
				return false;
			}

			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				switch (ProbeStage)
				{
				case 0:
				{
					HUD->CloseDevice();
					Save->ResetSaveData();
					Reno->ResetAllForPreview();
					Save->ApplyWestStudioLightingState();
					if (!FindWestRepair() || !FindWestDirt() || !FindWestSwitch())
						return Fail(TEXT("wave4 anchors missing"));
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewStudio()) return Fail(TEXT("before far view"));
					break;
				}
				case 1:
					ComputerSetup();
					Enter();
					break;
				case 2:
					Reno->CompleteAllForPreview();
					for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) It->SetClearedInstant();
					for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) It->MarkInstalled(nullptr, true);
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (!It->ActorHasTag(TEXT("M3_Repair_PierLamp")) && !It->ActorHasTag(TEXT("M3_Repair_LakeHouse2")) && !It->ActorHasTag(TEXT("M3_Repair_WestStudio"))) { Reno->NotifyRepairCompleted(*It); break; }
					Enter();
					break;
				case 3:
					Enter();
					break;
				case 4:
				{
					TArray<ALakesideRepairSpotActor*> Spots;
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
						if (It->ActorHasTag(TEXT("M3_Repair_PierLamp"))) Spots.Add(*It);
					if (Spots.Num() == 0) return Fail(TEXT("pier spots missing"));
					for (ALakesideRepairSpotActor* Spot : Spots) Spot->SetRepairedInstant(true);
					Reno->NotifyRepairCompleted(Spots[0]);
					break;
				}
				case 5:
					ComputerSetup();
					Enter();
					break;
				case 6:
					Enter();
					break;
				case 7:
				{
					HUD->CloseDevice();
					ALakesideRepairSpotActor* Spot = FindLakeRepair();
					if (!Spot) return Fail(TEXT("lake repair spot missing"));
					StandNorthWestOf(Spot, 170.0f);
					LookAt(Spot->GetActorLocation() + FVector(0.0f, 0.0f, 5.0f));
					TapKey(EKeys::Three);
					Wave4Clicks = 0;
					break;
				}
				case 8:
				{
					ALakesideDirtActor* Dirt = FindLakeDirt();
					if (!Dirt) return Fail(TEXT("lake dirt spot missing"));
					StandNorthWestOf(Dirt, 150.0f);
					LookAt(Dirt->GetActorLocation() + FVector(0.0f, 0.0f, 10.0f));
					TapKey(EKeys::Two);
					Key(EKeys::LeftMouseButton, IE_Pressed);
					break;
				}
				case 9:
					ComputerSetup();
					Enter();
					break;
				case 10:
					Enter();
					break;
				case 11:
				{
					HUD->CloseDevice();
					ALakesideRepairSpotActor* Spot = FindWestRepair();
					if (!Spot) return Fail(TEXT("west repair spot missing"));
					StandTowardStudio(Spot, 170.0f);
					LookAt(Spot->GetActorLocation() + FVector(0.0f, 0.0f, 5.0f));
					TapKey(EKeys::Three);
					Wave4Clicks = 0;
					break;
				}
				case 12:
				{
					ALakesideDirtActor* Dirt = FindWestDirt();
					if (!Dirt) return Fail(TEXT("west dirt spot missing"));
					StandTowardStudio(Dirt, 150.0f);
					LookAt(Dirt->GetActorLocation() + FVector(0.0f, 0.0f, 10.0f));
					TapKey(EKeys::Two);
					Key(EKeys::LeftMouseButton, IE_Pressed);
					break;
				}
				case 13:
				{
					ALakesideLightActor* Switch = FindWestSwitch();
					if (!Switch) return Fail(TEXT("west light switch missing"));
					Wave4LightWasOn = Switch->IsLightOn();
					StandTowardStudio(Switch, 170.0f);
					LookAt(Switch->GetActorLocation());
					Wave4Clicks = 0;
					break;
				}
				case 14:
					ComputerSetup();
					Enter();
					break;
				case 15:
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					if (!FarViewStudio()) return Fail(TEXT("after far view"));
					break;
				case 16:
				{
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					// Interior panorama from the back-right corner across
					// pendant and desk toward the front glass wall. The
					// floor trace starts inside the room (below the roof
					// slab), never from the sky.
					const FVector2D W = StudioRot(-260.0f, -350.0f);
					AActor* GlassAnchor = ByLabel(TEXT("WestStudio_MainGlass_1"));
					float GZ = GlassAnchor ? GlassAnchor->GetActorLocation().Z - 165.0f : 0.0f;
					FCollisionQueryParams QIn(SCENE_QUERY_STAT(Wave4GroundRoom), false, Pawn);
					FHitResult HitIn;
					const float TraceTop = GlassAnchor ? GlassAnchor->GetActorLocation().Z + 60.0f : 800.0f;
					if (World->LineTraceSingleByChannel(HitIn, FVector(W.X, W.Y, TraceTop), FVector(W.X, W.Y, -4000.0f), ECC_WorldStatic, QIn))
						GZ = HitIn.ImpactPoint.Z;
					Pawn->SetActorLocation(FVector(W.X, W.Y, GZ + 95.0f), false, nullptr, ETeleportType::TeleportPhysics);
					AActor* Glass = ByLabel(TEXT("WestStudio_MainGlass_1"));
					if (Glass) LookAt(Glass->GetActorLocation());
					Wave4Clicks = 0;
					break;
				}
				case 17:
					ComputerSetup();
					HUD->SetOsPage(5);
					break;
				case 18:
				{
					HUD->CloseDevice();
					TimeSub->ApplyPreset(ELakesideTimePreset::Dusk);
					AActor* Deck = ByLabel(TEXT("WestOverlook_Platform"));
					if (!Deck) return Fail(TEXT("overlook deck missing"));
					FVector Origin, Extent;
					Deck->GetActorBounds(false, Origin, Extent);
					Wave4DeckTop = Origin.Z + Extent.Z;
					const float A = FMath::DegreesToRadians(56.6f);
					const float C = FMath::Cos(A), S = FMath::Sin(A);
					const FVector Spot(Origin.X + (-120.0f * C - 120.0f * S), Origin.Y + (-120.0f * S + 120.0f * C), Wave4DeckTop + 92.0f);
					Pawn->SetActorLocation(Spot, false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(FVector(-4200.0, 1900.0, 300.0));
					break;
				}
				case 19:
				{
					TArray<AActor*> Stones;
					for (TActorIterator<AActor> It(World); It; ++It)
						if (It->GetActorNameOrLabel().StartsWith(TEXT("WestTrail_Stone_"))) Stones.Add(*It);
					if (Stones.Num() == 0) return Fail(TEXT("west trail stones missing"));
					AActor* Stone = Stones[Stones.Num() / 2];
					const FVector SL = Stone->GetActorLocation();
					const float CamX = SL.X - 280.0f;
					const float CamY = SL.Y - 280.0f;
					Pawn->SetActorLocation(FVector(CamX, CamY, GroundZAt(CamX, CamY) + 150.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(SL);
					break;
				}
				case 20:
				case 21:
				case 22:
				case 23:
				case 24:
				{
					const TCHAR* Ids[] = {TEXT("Sofa_Old"), TEXT("VintageFridge"), TEXT("GardenGrill"), TEXT("WoodenCrate"), TEXT("GardenStone_Small")};
					const int32 FurnitureIndex = ProbeStage - 20;
					const FLakesideFurnitureItem* Item = CatalogItem(Ids[FurnitureIndex]);
					if (!Item) return Fail(TEXT("new catalog item missing"));
					UStaticMesh* Mesh = LoadObject<UStaticMesh>(nullptr, *Item->MeshPath);
					if (!Mesh || Mesh->GetName().Contains(TEXT("Cube"))) return Fail(TEXT("new furniture mesh missing"));
					Wave4BalanceBefore = Save->GetBalance();
					if (!SelectCatalog(Ids[FurnitureIndex])) return Fail(TEXT("select new furniture"));
					Place->SetPlacementActive(true);
					Wave4TryIndex = 0;
					if (!FloorSpot(0)) return Fail(TEXT("floor spot missing"));
					break;
				}
				case 25:
					Wave4Clicks = 0;
					Wave4TryIndex = 0;
					Wave4KeepShotReady = false;
					Place->SetPlacementActive(true);
					if (!FloorSpot(0)) return Fail(TEXT("keep floor spot"));
					break;
				case 26:
				{
					Save->SetForceSaveFailureForTest(true);
					const int32 BalanceBefore = Save->GetBalance();
					const int32 PlacedBefore = Place->GetPlacedCount();
					const bool bSpend = Wallet->TrySpend(100);
					const bool bEarn = Wallet->TryEarn(100);
					bool bPlaced = true;
					if (SelectCatalog(TEXT("Sofa_Old")))
					{
						Place->SetPlacementActive(true);
						if (FloorSpot(0)) bPlaced = Place->TryPlaceCurrentItem();
						Place->SetPlacementActive(false);
					}
					const bool bRollbackOk = !bSpend && !bEarn && !bPlaced &&
						Save->GetBalance() == BalanceBefore && Place->GetPlacedCount() == PlacedBefore &&
						Commission->GetCommissionStateById(WestId) == ELakesideCommissionState::Delivered && Save->IsWestStudioLit();
					Save->SetForceSaveFailureForTest(false);
					const bool bSaveAgain = Save->SaveToDisk();
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA rollback spend=%d earn=%d placed=%d balance=%d placedCount=%d saveAgain=%d"),
						bSpend ? 1 : 0, bEarn ? 1 : 0, bPlaced ? 1 : 0, Save->GetBalance(), Place->GetPlacedCount(), bSaveAgain ? 1 : 0);
					if (!bRollbackOk || !bSaveAgain) return Fail(TEXT("rollback check"));
					break;
				}
				case 27:
					break;
				default: return Fail(TEXT("invalid stage"));
				}
			}
			// Real hammer work: timed clicks on the focused spot, no instant complete.
			if (ProbeStage == 7 || ProbeStage == 11)
			{
				ALakesideRepairSpotActor* Spot = ProbeStage == 7 ? FindLakeRepair() : FindWestRepair();
				const float Elapsed = Age - RenoStageAt;
				if (Spot && Wave4Clicks < Spot->GetMaxHits() && Elapsed >= 0.4f + Wave4Clicks * 0.55f)
				{
					LookAt(Spot->GetActorLocation() + FVector(0.0f, 0.0f, 5.0f));
					FHitResult AimHit;
					FCollisionQueryParams AimParams(SCENE_QUERY_STAT(Wave4Aim), false, Pawn);
					const FVector CamLoc = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const bool bAimHit = World->LineTraceSingleByChannel(AimHit, CamLoc, CamLoc + Pawn->GetFirstPersonCamera()->GetForwardVector() * 290.0f, ECC_Visibility, AimParams);
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=%d aim hit=%d actor=%s dist=%.1f clicks=%d"), ProbeStage,
						bAimHit ? 1 : 0,
						bAimHit && AimHit.GetActor() ? *AimHit.GetActor()->GetActorNameOrLabel() : TEXT("None"),
						bAimHit ? AimHit.Distance : -1.0f, Wave4Clicks);
					TapKey(EKeys::LeftMouseButton);
					++Wave4Clicks;
				}
				if (Elapsed < 3.2f) return true;
				if (!Spot || !Spot->IsRepaired()) return Fail(ProbeStage == 7 ? TEXT("lake repair real input") : TEXT("west repair real input"));
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=%d ok clicks=%d"), ProbeStage, Wave4Clicks);
				ProbeFrame = 0;
				++ProbeStage;
				return true;
			}
			// Real mop work: hold the scrub button until the stain progress ends.
			if (ProbeStage == 8 || ProbeStage == 12)
			{
				if (Age - RenoStageAt < 5.0f) return true;
				Key(EKeys::LeftMouseButton, IE_Released);
				bool bDone = false;
				if (ProbeStage == 8)
				{
					ALakesideDirtActor* Dirt = FindLakeDirt();
					bDone = Dirt && Dirt->IsCleaned() && Reno->AreLakeHouse2TargetsDone();
				}
				else
				{
					ALakesideDirtActor* Dirt = FindWestDirt();
					bDone = Dirt && Dirt->IsCleaned() && Reno->AreWestStudioTargetsDone();
				}
				if (!bDone) return Fail(ProbeStage == 8 ? TEXT("lake dirt real input") : TEXT("west dirt real input"));
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=%d ok"), ProbeStage);
				ProbeFrame = 0;
				RenoStageAt = Age;
				++ProbeStage;
				return true;
			}
			// Real switch press: wait for the camera to settle before tapping E.
			if (ProbeStage == 13 && Wave4Clicks == 0 && Age - RenoStageAt >= 0.4f)
			{
				ALakesideLightActor* Switch = FindWestSwitch();
				if (Switch)
				{
					LookAt(Switch->GetActorLocation());
					FHitResult AimHit;
					FCollisionQueryParams AimParams(SCENE_QUERY_STAT(Wave4Aim13), false, Pawn);
					const FVector CamLoc = Pawn->GetFirstPersonCamera()->GetComponentLocation();
					const bool bAimHit = World->LineTraceSingleByChannel(AimHit, CamLoc, CamLoc + Pawn->GetFirstPersonCamera()->GetForwardVector() * 300.0f, ECC_Visibility, AimParams);
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage13 aim hit=%d actor=%s dist=%.1f wasOn=%d"),
						bAimHit ? 1 : 0,
						bAimHit && AimHit.GetActor() ? *AimHit.GetActor()->GetActorNameOrLabel() : TEXT("None"),
						bAimHit ? AimHit.Distance : -1.0f, Wave4LightWasOn ? 1 : 0);
					TapKey(EKeys::E);
					Wave4Clicks = 1;
				}
			}
			// Interior panorama: re-aim once the camera settles.
			if (ProbeStage == 16 && Wave4Clicks == 0 && Age - RenoStageAt >= 0.5f)
			{
				AActor* Glass = ByLabel(TEXT("WestStudio_MainGlass_1"));
				if (Glass)
				{
					FVector GO, GE;
					Glass->GetActorBounds(false, GO, GE);
					LookAt(FVector(GO.X, GO.Y, GO.Z + 20.0f));
					Wave4Clicks = 1;
				}
			}
			// Furniture cycle: place and refund the new piece, walking the
			// candidate grid until a spot passes the real validity trace.
			if (ProbeStage >= 20 && ProbeStage <= 24)
			{
				if (Age - RenoStageAt < 0.35f) return true;
				const TCHAR* Ids[] = {TEXT("Sofa_Old"), TEXT("VintageFridge"), TEXT("GardenGrill"), TEXT("WoodenCrate"), TEXT("GardenStone_Small")};
				const int32 FurnitureIndex = ProbeStage - 20;
				const FLakesideFurnitureItem* Item = CatalogItem(Ids[FurnitureIndex]);
				if (!Item) return Fail(TEXT("stage furniture catalog"));
				if (Place->TryPlaceCurrentItem())
				{
					if (Save->GetBalance() != Wave4BalanceBefore - Item->Price || CountRecords(Ids[FurnitureIndex]) < 1)
						return Fail(TEXT("stage furniture charge"));
					ALakesidePlacedFurnitureActor* Placed = FindPlaced(Ids[FurnitureIndex]);
					if (!Placed || !Place->RemoveFurniture(Placed)) return Fail(TEXT("stage furniture remove"));
					Place->SetPlacementActive(false);
					if (Save->GetBalance() != Wave4BalanceBefore || CountRecords(Ids[FurnitureIndex]) > 0)
						return Fail(TEXT("stage furniture refund"));
					UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=%d ok furniture=%s"), ProbeStage, Ids[FurnitureIndex]);
					ProbeFrame = 0;
					Wave4TryIndex = 0;
					++ProbeStage;
					return true;
				}
				if (++Wave4TryIndex > 14) return Fail(TEXT("stage furniture place"));
				if (!FloorSpot(Wave4TryIndex)) return Fail(TEXT("stage furniture floor"));
				RenoStageAt = Age;
				return true;
			}
			// Keep two new pieces placed for the reload check, same grid walk.
			if (ProbeStage == 25 && !Wave4KeepShotReady)
			{
				const TCHAR* KeepIds[] = {TEXT("Sofa_Old"), TEXT("GardenGrill")};
				if (Age - RenoStageAt < 0.35f) return true;
				if (Wave4Clicks < 2)
				{
					if (!SelectCatalog(KeepIds[Wave4Clicks])) return Fail(TEXT("select keep furniture"));
					if (Place->TryPlaceCurrentItem())
					{
						++Wave4Clicks;
						Wave4TryIndex = 0;
						if (!FloorSpot(0)) return Fail(TEXT("keep floor spot"));
					}
					else
					{
						if (++Wave4TryIndex > 14) return Fail(TEXT("keep place failed"));
						if (!FloorSpot(Wave4TryIndex)) return Fail(TEXT("keep floor spot"));
					}
					RenoStageAt = Age;
					return true;
				}
				Place->SetPlacementActive(false);
				AActor* Sofa = FindPlaced(TEXT("Sofa_Old"));
				if (Sofa)
				{
					const FVector Spot = Sofa->GetActorLocation();
					Pawn->SetActorLocation(FVector(Spot.X - 420.0f, Spot.Y - 320.0f, Spot.Z + 220.0f), false, nullptr, ETeleportType::TeleportPhysics);
					LookAt(Spot + FVector(0.0f, 0.0f, 40.0f));
				}
				Wave4KeepShotReady = true;
				RenoStageAt = Age;
				return true;
			}
			if (ProbeStage == 27)
			{
				if (Age - RenoStageAt < 1.2f || FScreenshotRequest::IsScreenshotRequested()) return true;
				MoveWave4Shots();
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA completed studio1150 catalog20 trail"));
				FPlatformMisc::RequestExit(false, TEXT("Wave4QA.Done"));
				return false;
			}
			if (Age - RenoStageAt < 1.0f) return true;
			switch (ProbeStage)
			{
			case 0:
			{
				const int32 StudioCount = CountPrefix(TEXT("WestStudio_"));
				const int32 VegCount = VegInstances();
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA counts studio=%d veg=%d catalog=%d"),
					StudioCount, VegCount, Reno->GetFurnitureCatalog().Num());
				if (StudioCount < 60 || VegCount != 416 || Reno->GetFurnitureCatalog().Num() != 20 ||
					Reno->AreWestStudioTargetsDone())
					return Fail(TEXT("stage0 counts"));
				if (FMath::Abs(LightIntensity(TEXT("WestStudio_LightRect")) - 0.8f) > 0.01f ||
					LightIntensity(TEXT("WestStudio_LightPendant")) != 0.0f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_LightFire")) - 1.5f) > 0.01f ||
					LightIntensity(TEXT("WestStudio_DeckLight_0")) != 0.0f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_GuardLight")) - 2.0f) > 0.01f)
					return Fail(TEXT("stage0 watch glow"));
				Shot(TEXT("w4_01_studio_before_far"));
				break;
			}
			case 1:
				if (!Commission->IsAccepted() || Save->GetBalance() != 160) return Fail(TEXT("stage1 shed accept"));
				break;
			case 2:
				if (!Commission->IsDelivered() || Save->GetBalance() != 1660 ||
					Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::NotAccepted ||
					Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::NotAccepted ||
					Commission->GetCommissionStateById(WestId) != ELakesideCommissionState::NotAccepted ||
					Reno->AreWestStudioTargetsDone() || !Reno->AreShedErrandsDone() || !Reno->AreHomeErrandsDone())
					return Fail(TEXT("stage2 first delivery isolation"));
				break;
			case 3:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Accepted) return Fail(TEXT("stage3 pier accept"));
				break;
			case 4:
				if (!Reno->ArePierLampsRepaired()) return Fail(TEXT("stage4 pier repairs"));
				break;
			case 5:
				if (Commission->GetCommissionStateById(PierId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(PierId) != 650 || Save->GetBalance() != 2310 || !Save->IsPierLit())
					return Fail(TEXT("stage5 pier delivery"));
				break;
			case 6:
				if (Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Accepted) return Fail(TEXT("stage6 lake accept"));
				break;
			case 9:
				if (Commission->GetCommissionStateById(LakeId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(LakeId) != 980 || Save->GetBalance() != 3290 || !Save->IsLakeHouse2Lit() ||
					Commission->GetCommissionStateById(WestId) != ELakesideCommissionState::NotAccepted ||
					Reno->AreWestStudioTargetsDone())
					return Fail(TEXT("stage9 lake delivery isolation"));
				break;
			case 10:
				if (Commission->GetCommissionStateById(WestId) != ELakesideCommissionState::Accepted) return Fail(TEXT("stage10 west accept"));
				Shot(TEXT("w4_02_ui_commission"));
				break;
			case 13:
			{
				ALakesideLightActor* Switch = FindWestSwitch();
				if (!Switch || Switch->IsLightOn() == Wave4LightWasOn) return Fail(TEXT("stage13 light switch real input"));
				break;
			}
			case 14:
				if (Commission->GetCommissionStateById(WestId) != ELakesideCommissionState::Delivered ||
					Commission->GetLastBasePayoutById(WestId) != 1150 || Save->GetBalance() != 4440 || !Save->IsWestStudioLit())
					return Fail(TEXT("stage14 west delivery"));
				break;
			case 15:
				if (FMath::Abs(LightIntensity(TEXT("WestStudio_LightRect")) - 9.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_LightPendant")) - 18.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_LightFire")) - 14.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_DeckLight_0")) - 10.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_DeckLight_1")) - 10.0f) > 0.01f ||
					FMath::Abs(LightIntensity(TEXT("WestStudio_GuardLight")) - 4.0f) > 0.01f)
					return Fail(TEXT("stage15 warm lights"));
				Shot(TEXT("w4_03_studio_after_far"));
				break;
			case 16:
				if (LightIntensity(TEXT("WestStudio_LightRect")) <= 0.0f) return Fail(TEXT("stage16 interior lights"));
				Shot(TEXT("w4_04_studio_interior"));
				break;
			case 17:
				if (!HUD->IsDesktopOpen()) return Fail(TEXT("stage17 saves page open"));
				Shot(TEXT("w4_09_saves_page"));
				break;
			case 18:
			{
				const UCharacterMovementComponent* Move = Pawn->GetCharacterMovement();
				if (Wave4DeckTop < 0.0f || !Move ||
					FMath::Abs(Pawn->GetActorLocation().Z - Wave4DeckTop) > 130.0 ||
					!Move->IsMovingOnGround())
					return Fail(TEXT("overlook grounded"));
				Shot(TEXT("w4_06_overlook_view"));
				break;
			}
			case 19:
			{
				int32 Sampled = 0;
				int32 Failures = 0;
				for (TActorIterator<AActor> It(World); It; ++It)
				{
					const FString Label = It->GetActorNameOrLabel();
					if (!Label.StartsWith(TEXT("WestTrail_Stone_")) && !Label.StartsWith(TEXT("WestTrail_Board_"))) continue;
					++Sampled;
					FVector Origin, Extent;
					It->GetActorBounds(false, Origin, Extent);
					FCollisionQueryParams Q(SCENE_QUERY_STAT(Wave4Trail), false, Pawn);
					Q.AddIgnoredActor(*It);
					const FVector Top = Origin + FVector(0.0f, 0.0f, Extent.Z + 20.0f);
					const FVector Bottom = Origin - FVector(0.0f, 0.0f, Extent.Z + 60.0f);
					FHitResult Hit;
					const bool bHit = World->LineTraceSingleByChannel(Hit, Top, Bottom, ECC_WorldStatic, Q);
					if (!bHit || Hit.ImpactPoint.Z > Origin.Z + Extent.Z + 25.0f)
					{
						if (Failures < 15)
							UE_LOG(LogLakeside, Warning, TEXT("Wave4QA trail fail label=%s origin=%s extent=%s hit=%d actor=%s point=%s"), *Label, *Origin.ToString(), *Extent.ToString(), bHit ? 1 : 0, bHit && Hit.GetActor() ? *Hit.GetActor()->GetActorNameOrLabel() : TEXT("None"), bHit ? *Hit.ImpactPoint.ToString() : TEXT("None"));
						++Failures;
					}
				}
				UE_LOG(LogLakeside, Display, TEXT("Wave4QA trail sampled=%d failures=%d"), Sampled, Failures);
				if (Sampled == 0 || Failures > 0) return Fail(TEXT("west trail grounded"));
				Shot(TEXT("w4_07_west_trail"));
				break;
			}
			case 25:
				if (Reno->GetFurnitureCatalog().Num() != 20 || Save->GetBalance() != 2920 ||
					CountRecords(TEXT("Sofa_Old")) < 1 || CountRecords(TEXT("GardenGrill")) < 1)
					return Fail(TEXT("stage25 kept furniture"));
				Shot(TEXT("w4_05_furniture_new"));
				break;
			case 26:
			case 27:
				break;
			default:
				break;
			}
			UE_LOG(LogLakeside, Display, TEXT("Wave4QA stage=%d ok balance=%d west=%d lit=%d"), ProbeStage, Save->GetBalance(), (int32)Commission->GetCommissionStateById(WestId), Save->IsWestStudioLit() ? 1 : 0);
			ProbeFrame = 0;
			++ProbeStage;
			return true;
		}

		bool TickRenoShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			ALakesidePaintWallActor* Wall = nullptr;
			for (TActorIterator<ALakesidePaintWallActor> It(PC->GetWorld()); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			}
			if (!Wall) { UE_LOG(LogLakeside, Error, TEXT("RenoQA missing wall")); return false; }
			auto Input = [PC](FKey Key, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), Key, Event, FPlatformTime::Cycles64()));
			};
			if (ProbeFrame == 0)
			{
				RenoStageAt = Age;
				Pawn->SetActorLocation(FVector(-155, -155, 124), false, nullptr, ETeleportType::TeleportPhysics);
				Pawn->SetCurrentTool(ELakesideTool::Roller);
				if (ProbeStage == 0 || ProbeStage == 10) Wall->ResetWallState();
				if (ProbeStage == 11)
				{
					ULakesideSaveGameSubsystem* Save = PC->GetWorld()->GetSubsystem<ULakesideSaveGameSubsystem>();
					ULakesideRenovationSubsystem* Reno = PC->GetWorld()->GetSubsystem<ULakesideRenovationSubsystem>();
					if (!Save || !Reno || !Save->LoadFromDisk())
					{
						UE_LOG(LogLakeside, Error, TEXT("RenoQA disk reload failed"));
						FPlatformMisc::RequestExit(false, TEXT("RenoQA.Failed")); return false;
					}
					Reno->RegisterPaintWall(Wall);
				}
				if (ProbeStage == 9) { Input(EKeys::C, IE_Pressed); Input(EKeys::C, IE_Released); }
				int32 Strip = INDEX_NONE;
				if (ProbeStage >= 1 && ProbeStage <= 3) Strip = ProbeStage - 1;
				if (ProbeStage >= 5 && ProbeStage <= 7) Strip = ProbeStage - 2;
				if (ProbeStage == 9) Strip = 0;
				const float LocalY = Strip == INDEX_NONE ? 0.0f :
					-Wall->WallDimensions.Y * 0.5f + (Strip + 0.5f) * Wall->WallDimensions.Y / Wall->GetTotalStripCount();
				const FVector Eye = Pawn->FindComponentByClass<UCameraComponent>()->GetComponentLocation();
				PC->SetControlRotation((Wall->GetActorTransform().TransformPosition(FVector(0, LocalY, 112)) - Eye).Rotation());
			}
			const bool bPaint = (ProbeStage >= 1 && ProbeStage <= 3) || (ProbeStage >= 5 && ProbeStage <= 7) || ProbeStage == 9;
			// Wait a frame for the interact ray to follow the new camera before holding the button.
			if (ProbeFrame == 2 && bPaint) Input(EKeys::LeftMouseButton, IE_Pressed);
			++ProbeFrame;
			if (ProbeStage == 9)
			{
				for (UStaticMeshComponent* Mesh : TInlineComponentArray<UStaticMeshComponent*>(Wall))
				{
					if (Mesh->GetName().StartsWith(TEXT("WallWeathering_")) && Mesh->IsVisible())
					{
						UE_LOG(LogLakeside, Error, TEXT("RenoQA weathering returned during recolor"));
						FPlatformMisc::RequestExit(false, TEXT("RenoQA.Failed")); return false;
					}
				}
			}
			if (Age - RenoStageAt < 1.5f) return true;
			Input(EKeys::LeftMouseButton, IE_Released);
			const int32 Expected = ProbeStage == 0 || ProbeStage == 10 ? 0 : ProbeStage <= 3 ? ProbeStage :
				ProbeStage == 4 ? 3 : ProbeStage <= 7 ? ProbeStage - 1 : 6;
			int32 Visible = 0;
			for (UStaticMeshComponent* Mesh : TInlineComponentArray<UStaticMeshComponent*>(Wall))
			{
				if (Mesh->GetName().StartsWith(TEXT("WallWeathering_")) && Mesh->IsVisible()) ++Visible;
			}
			if (Wall->GetPaintedStripCount() != Expected || Visible != 6 - Expected)
			{
				UE_LOG(LogLakeside, Error, TEXT("RenoQA stage=%d painted=%d expected=%d visible=%d"),
					ProbeStage, Wall->GetPaintedStripCount(), Expected, Visible);
				FPlatformMisc::RequestExit(false, TEXT("RenoQA.Failed")); return false;
			}
			UE_LOG(LogLakeside, Display, TEXT("RenoQA stage=%d painted=%d visible=%d"), ProbeStage, Expected, Visible);
			if (ProbeStage == 0 || ProbeStage == 4 || ProbeStage == 8)
			{
				FScreenshotRequest::RequestScreenshot(true);
			}
			if (++ProbeStage > 11)
			{
				UE_LOG(LogLakeside, Display, TEXT("RenoQA completed input paint recolor reset restore"));
				bRenoShot = false;
				FPlatformMisc::RequestExit(false, TEXT("DisplayQA.RenoShot")); return false;
			}
			ProbeFrame = 0;
			return true;
		}
		bool bPolishShot = false;
		bool bLightQA = false;
		bool bPerfSweep = false;
		bool bTrashChecked = false;
		bool bProbePlaced = false;
		bool bWaitingForShot = false;
		FKey Held;

		bool TickPerfSweep(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			struct FSweepStage
			{
				const TCHAR* Name;
				const TCHAR* Cmds;
				bool bProfile;
				bool bShot;
			};
			static const FSweepStage Stages[] = {
				{TEXT("cur"),           TEXT(""), false, true},
				{TEXT("rt12"),          TEXT("r.Shadow.RadiusThreshold 0.12"), false, false},
				{TEXT("rt15_ds28"),     TEXT("r.Shadow.RadiusThreshold 0.15;r.Shadow.DistanceScale 0.28"), false, true},
				{TEXT("rt12_ds30_n15"), TEXT("r.Shadow.RadiusThreshold 0.12;r.Shadow.DistanceScale 0.30;r.Nanite.MaxPixelsPerEdge 1.5"), false, true},
				{TEXT("rt15_b4_n15"),   TEXT("r.Shadow.RadiusThreshold 0.15;r.Shadow.DistanceScale 0.28;r.Shadow.NaniteLODBias 4;r.Nanite.MaxPixelsPerEdge 1.5"), false, true},
				{TEXT("cur_n2"),        TEXT("r.Shadow.RadiusThreshold 0.08;r.Shadow.DistanceScale 0.35;r.Shadow.NaniteLODBias 3;r.Nanite.MaxPixelsPerEdge 2.0"), false, false},
			};
			UWorld* World = PC->GetWorld();
			if (!bProbePlaced)
			{
				const FVector2D Mid = FMath::Lerp(Trail[0], Trail[1], 0.55);
				FHitResult Hit;
				FCollisionQueryParams Params;
				Params.AddIgnoredActor(Pawn);
				const bool bHit = World->LineTraceSingleByChannel(Hit, FVector(Mid.X, Mid.Y, 1600.0), FVector(Mid.X, Mid.Y, 200.0), ECC_Visibility, Params);
				const float HalfHeight = Pawn->GetSimpleCollisionHalfHeight();
				const FVector Target = bHit ? (Hit.Location + FVector(0, 0, HalfHeight + 2.0)) : FVector(Mid.X, Mid.Y, 860.0);
				Pawn->SetActorLocation(Target, false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(FVector(Trail[1] - Mid, 0).Rotation());
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowUI 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.UnicodeOutput 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.Sort 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ThresholdPercent 0.3"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowEmptyQueues 0"));
				bProbePlaced = true;
				ProbeStage = 0;
				ProbeFrame = 0;
				return true;
			}
			if (ProbeStage >= UE_ARRAY_COUNT(Stages)) return false;
			const FSweepStage& S = Stages[ProbeStage];
			if (ProbeFrame == 0)
			{
				if (S.Cmds && S.Cmds[0])
				{
					TArray<FString> Parts;
					FString(S.Cmds).ParseIntoArray(Parts, TEXT(";"), true);
					for (const FString& C : Parts) PC->ConsoleCommand(C);
				}
				UE_LOG(LogLakeside, Display, TEXT("PerfSweep stage=%s"), S.Name);
			}
			else if (ProbeFrame == 25)
			{
				CSV_EVENT_GLOBAL(TEXT("Sweep_%s_Start"), S.Name);
			}
			else if (ProbeFrame == 115)
			{
				CSV_EVENT_GLOBAL(TEXT("Sweep_%s_End"), S.Name);
				if (S.bProfile)
				{
					UE_LOG(LogLakeside, Display, TEXT("PerfSweep ProfileGPU stage=%s"), S.Name);
					PC->ConsoleCommand(TEXT("ProfileGPU"));
				}
			}
			else if (ProbeFrame == 120 && S.bShot)
			{
				FScreenshotRequest::RequestScreenshot(true);
				UE_LOG(LogLakeside, Display, TEXT("PerfSweep shot stage=%s"), S.Name);
			}
			else if (ProbeFrame == 132)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				++ProbeStage;
				ProbeFrame = 0;
				return ProbeStage < UE_ARRAY_COUNT(Stages);
			}
			++ProbeFrame;
			return true;
		}

		bool TickLightQA(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			// 0: EXACT spawn view looking forward into the pine forest (no teleport!)
			// 1: spawn turning back toward the Cessna & sea (capture quickly ~0.4s after turn to test flashbang!)
			// 2: spawn facing sea settled (~1.5s)
			// 3: mid-forest bridge / shaded canopy trail
			// 4: reveal overlook looking down at lake (~0.4s after emerging from shade!)
			// 5: reveal overlook settled
			// 6: shed doorway repair (before)
			// 7: lodge interior looking out to lake window
			static constexpr int32 Total = 8;
			if (ProbeStage >= Total)
			{
				FPlatformMisc::RequestExit(false, TEXT("DisplayQA.LightQA"));
				return false;
			}
			const float EyeOffset = Pawn->GetFirstPersonCamera() ? (Pawn->GetFirstPersonCamera()->GetComponentLocation().Z - Pawn->GetActorLocation().Z) : 78.0f;
			auto PlaceLook = [&](FVector CamPos, FVector Target)
			{
				Pawn->SetActorLocation(FVector(CamPos.X, CamPos.Y, CamPos.Z - EyeOffset), false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation((Target - CamPos).Rotation());
			};
			if (ProbeFrame == 0)
			{
				switch (ProbeStage)
				{
				case 0:
					// Exact default PlayerStart heading into forest!
					break;
				case 1:
					PlaceLook(FVector(-18850, -4200, 185), FVector(-21200, -4250, -10));
					break;
				case 2:
					break;
				case 3:
					PlaceLook(FVector(-14600, -5900, 595), FVector(-11600, -6400, 680));
					break;
				case 4:
					PlaceLook(FVector(-5600, -4800, 960), FVector(-2800, 1200, 120));
					break;
				case 5:
					break;
				case 6:
					PlaceLook(FVector(-2565, 5880, 145), FVector(-2565, 6045, 38));
					break;
				case 7:
					PlaceLook(FVector(-120, -120, 214), FVector(-3000, 120, 100));
					break;
				default:
					break;
				}
			}
			const int32 CaptureFrame = (ProbeStage == 1 || ProbeStage == 4) ? 16 : 60;
			if (ProbeFrame == CaptureFrame)
			{
				UE_LOG(LogLakeside, Display, TEXT("LightQA capture stage=%d frame=%d"), ProbeStage, ProbeFrame);
				FScreenshotRequest::RequestScreenshot(true);
			}
			else if (ProbeFrame == CaptureFrame + 14)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				++ProbeStage;
				ProbeFrame = 0;
				return true;
			}
			++ProbeFrame;
			return true;
		}

		bool TickPolishShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			// 0: spawn looking back at sea (exposure check)
			// 1: reveal overlook looking at lake + lodge (exposure check)
			// 2: shed repair BEFORE (loose textured plank + nails inside doorway)
			// 3: shed repair AFTER (completely clean floor!)
			// 4: home deck repair BEFORE
			// 5: quest tracker expanded (inside home)
			// 6: quest tracker collapsed (L)
			// 7: phone chat tab (M)
			// 8: phone tasks tab
			// 9: desktop mail page (F in study)
			// 10: desktop commission 2-column page
			// 11: desktop furniture shop grid
			// 12: desktop finance KPI page
			// 13: desktop display settings page
			static constexpr int32 TotalStages = 14;
			if (ProbeStage >= TotalStages)
			{
				FPlatformMisc::RequestExit(false, TEXT("DisplayQA.PolishShot"));
				return false;
			}
			ALakesideHUD* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			UWorld* World = PC->GetWorld();
			const float EyeOffset = Pawn->GetFirstPersonCamera() ? (Pawn->GetFirstPersonCamera()->GetComponentLocation().Z - Pawn->GetActorLocation().Z) : 78.0f;

			auto PlaceLook = [&](FVector CamPos, FVector Target)
			{
				Pawn->SetActorLocation(FVector(CamPos.X, CamPos.Y, CamPos.Z - EyeOffset), false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation((Target - CamPos).Rotation());
			};
			auto FindRepair = [&](FName Tag) -> ALakesideRepairSpotActor*
			{
				for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
				{
					if (It->ActorHasTag(Tag)) return *It;
				}
				return nullptr;
			};

			if (ProbeFrame == 0)
			{
				switch (ProbeStage)
				{
				case 0:
					if (HUD) HUD->CloseDevice();
					Pawn->SetCurrentTool(ELakesideTool::Hand);
					PlaceLook(FVector(-18850, -4200, 185), FVector(-21200, -4250, -10));
					break;
				case 1:
					PlaceLook(FVector(-5600, -4800, 960), FVector(-2800, 1200, 120));
					break;
				case 2:
					if (ALakesideRepairSpotActor* S = FindRepair(TEXT("M2_Repair_Shed")))
					{
						S->ResetRepairState();
						const FBox B = S->GetComponentsBoundingBox(true);
						UE_LOG(LogLakeside, Display, TEXT("PolishRepair ShedBefore min=%s max=%s hidden=%d"),
							*B.Min.ToString(), *B.Max.ToString(), S->IsHidden() ? 1 : 0);
					}
					Pawn->SetCurrentTool(ELakesideTool::Hammer);
					PlaceLook(FVector(-2565, 5880, 145), FVector(-2565, 6045, 38));
					break;
				case 3:
					if (ALakesideRepairSpotActor* S = FindRepair(TEXT("M2_Repair_Shed")))
					{
						S->SetRepairedInstant(true);
						UE_LOG(LogLakeside, Display, TEXT("PolishRepair ShedAfter repaired=%d"), S->IsRepaired() ? 1 : 0);
					}
					PlaceLook(FVector(-2565, 5880, 145), FVector(-2565, 6045, 38));
					break;
				case 4:
					if (ALakesideRepairSpotActor* S = FindRepair(TEXT("M2_Repair_Deck")))
					{
						S->ResetRepairState();
					}
					PlaceLook(FVector(-660, -255, 130), FVector(-535, -160, 38));
					break;
				case 5:
					Pawn->SetCurrentTool(ELakesideTool::Hand);
					PlaceLook(FVector(-240, -120, 200), FVector(220, -120, 140));
					if (HUD) HUD->SetQuestTrackerExpanded(true);
					break;
				case 6:
					if (HUD) HUD->ToggleQuestTracker();
					UE_LOG(LogLakeside, Display, TEXT("PolishTracker expanded=%d"), HUD && HUD->IsQuestTrackerExpanded() ? 1 : 0);
					break;
				case 7:
					if (HUD) { HUD->SetQuestTrackerExpanded(true); HUD->ToggleDevice(false); HUD->SetPhoneTab(0); }
					break;
				case 8:
					if (HUD) HUD->SetPhoneTab(1);
					break;
				case 9:
					if (HUD) HUD->CloseDevice();
					PlaceLook(FVector(240, 20, 200), FVector(370, 35, 120));
					break;
				case 10:
					if (HUD) HUD->SetOsPage(1);
					break;
				case 11:
					if (HUD) HUD->SetOsPage(2);
					break;
				case 12:
					if (HUD) HUD->SetOsPage(3);
					break;
				case 13:
					if (HUD) HUD->SetOsPage(4);
					break;
				default:
					break;
				}
			}
			else if (ProbeStage == 9 && ProbeFrame == 30)
			{
				if (HUD) { HUD->ToggleDevice(true); HUD->SetOsPage(0); }
			}
			else if (ProbeFrame == 48)
			{
				UE_LOG(LogLakeside, Display, TEXT("PolishShot capture stage=%d"), ProbeStage);
				FScreenshotRequest::RequestScreenshot(true);
			}
			else if (ProbeFrame == 62)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				++ProbeStage;
				ProbeFrame = 0;
				return true;
			}
			++ProbeFrame;
			return true;
		}


		bool bTrashFlowShot = false;
		FVector TrashStart = FVector::ZeroVector;
		bool TickTrashFlowShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesideTrashActor* Item = nullptr;
			ALakesideTrashActor* Other = nullptr;
			ALakesideTrashBinActor* Bin = nullptr;
			for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) {
				if (It->ActorHasTag(TEXT("M2_Trash_Box1"))) Item = *It;
				if (It->ActorHasTag(TEXT("M2_Trash_Bag"))) Other = *It;
			}
			for (TActorIterator<ALakesideTrashBinActor> It(World); It; ++It) Bin = *It;
			auto Fail = [this, Item, Pawn]() {
				UE_LOG(LogLakeside, Error, TEXT("TrashQA failed stage=%d held=%d cleared=%d loc=%s tool=%d"), ProbeStage,
					Item && Item->IsHeld(), Item && Item->IsCleared(), Item ? *Item->GetActorLocation().ToString() : TEXT("none"), int(Pawn->GetCurrentTool()));
				FPlatformMisc::RequestExit(false, TEXT("TrashQA.Failed")); return false;
			};
			if (!Save || !Reno || !Item || !Other || !Bin) return Fail();
			auto Input = [PC](FKey K) {
				for (auto E : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), K, E, FPlatformTime::Cycles64()));
			};
			if (ProbeStage == 15) {
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("TrashQA completed pickup miss tool occupied drop boundary reset reload"));
				FPlatformMisc::RequestExit(false, TEXT("TrashQA.Done")); return false;
			}
			if (ProbeFrame++ == 0) {
				RenoStageAt = Age;
				if (ProbeStage == 0) {
					Save->ResetSaveData(); Reno->ResetAllForPreview(); TrashStart = Item->GetActorLocation();
					Pawn->SetActorLocation(FVector(-180,-160,124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
				}
				if (ProbeStage == 1) PC->SetControlRotation(FRotator(35,0,0));
				if (ProbeStage == 3 || ProbeStage == 5 || ProbeStage == 7 || ProbeStage == 8 || ProbeStage == 9 || ProbeStage == 10) {
					Item->ResetTrashState(); Other->ResetTrashState(); Pawn->SetCurrentTool(ELakesideTool::Hand); Item->Grab(Pawn);
				}
				if (ProbeStage == 3 || ProbeStage == 5) PC->SetControlRotation(FRotator(35,0,0));
				if (ProbeStage == 4) { Pawn->SetCurrentTool(ELakesideTool::Hand); Item->Grab(Pawn); Input(EKeys::Two); }
				if (ProbeStage == 5) { Item->ThrowFromCamera(Pawn); Other->Grab(Pawn); }
				if (ProbeStage == 6) { Other->ResetTrashState(); Item->Grab(Pawn); }
				if (ProbeStage == 8) {
					Item->ThrowFromCamera(Pawn,0); Item->SetActorLocation(Bin->GetDropTargetLocation()+FVector(95,0,0),false,nullptr,ETeleportType::TeleportPhysics);
				}
				if (ProbeStage == 9) {
					Item->ThrowFromCamera(Pawn,0); Item->GetMeshComponent()->SetSimulatePhysics(false);
					Item->SetActorLocation(Bin->GetDropTargetLocation()+FVector(0,0,80),false,nullptr,ETeleportType::TeleportPhysics);
					Item->GetMeshComponent()->SetSimulatePhysics(true);
					Item->GetMeshComponent()->SetPhysicsLinearVelocity(FVector(0,0,-60));
					Item->GetMeshComponent()->SetPhysicsAngularVelocityInDegrees(FVector::ZeroVector);
				}
				if (ProbeStage == 10) { Item->DepositIntoBin(Bin->GetDropTargetLocation()); Item->ResetTrashState(); }
				if (ProbeStage == 11) {
					Item->Grab(Pawn); Item->DepositIntoBin(Bin->GetDropTargetLocation());
				}
				if (ProbeStage == 12) {
					Item->ResetTrashState(); if (!Save->LoadFromDisk()) return Fail(); Reno->RegisterTrash(Item);
				}
				if (ProbeStage == 13) { Item->ResetTrashState(); Other->ResetTrashState(); }
				if (ProbeStage == 14) { Item->Grab(Pawn); PC->SetControlRotation((Bin->GetDropTargetLocation()-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation()); }
			}
			if (ProbeFrame == 4) {
				if (ProbeStage == 0) PC->SetControlRotation((Item->GetComponentsBoundingBox(true).GetCenter()-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (ProbeStage == 6) PC->SetControlRotation(FRotator(0,0,0));
				if (ProbeStage == 2) Pawn->SetActorLocation(FVector(-215,95,124),false,nullptr,ETeleportType::TeleportPhysics);
				if (ProbeStage == 2) PC->SetControlRotation((Bin->GetDropTargetLocation()-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			}
			if (ProbeFrame == 12) {
				if (ProbeStage == 0 || ProbeStage == 2 || ProbeStage == 6 || ProbeStage == 7) Input(EKeys::E);
				if (ProbeStage == 1 || ProbeStage == 3 || ProbeStage == 14) Input(EKeys::LeftMouseButton);
				if (ProbeStage == 3) Input(EKeys::Two);
				if (ProbeStage == 4 || ProbeStage == 7) Item->SetActorLocation(FVector(0,0,-400),false,nullptr,ETeleportType::TeleportPhysics);
			}
			const float Wait = (ProbeStage == 1 || ProbeStage == 3 || ProbeStage == 5) ? 3.8f : (ProbeStage == 6 || ProbeStage == 14) ? 2.4f : 1.0f;
			if (Age-RenoStageAt < Wait || ProbeFrame < 16) return true;
			if ((ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 7) && (!Item->IsHeld() || Pawn->GetHeldTrash()!=Item)) return Fail();
			if ((ProbeStage == 2 || ProbeStage == 9 || ProbeStage == 11 || ProbeStage == 12 || ProbeStage == 14) && (!Item->IsCleared() || !Item->IsHidden() || Item->IsActorTickEnabled())) return Fail();
			if ((ProbeStage == 3 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 10 || ProbeStage == 13) &&
				(Item->IsHeld() || Item->IsCleared() || Item->IsActorTickEnabled() || !Item->GetActorLocation().Equals(TrashStart,.5))) return Fail();
			if ((ProbeStage == 3 || ProbeStage == 4) && Pawn->GetCurrentTool()!=ELakesideTool::Mop) return Fail();
			if (ProbeStage == 5 && Pawn->GetHeldTrash()!=Other) return Fail();
			if (ProbeStage == 8 && Item->IsCleared()) return Fail();
			if (ProbeStage == 6 && (Item->IsHeld() || Item->IsCleared() || Item->IsActorTickEnabled() || !ILakesideInteractable::Execute_CanInteract(Item,Pawn) || FMath::Abs(Item->GetComponentsBoundingBox(true).Min.Z-36.f)>3.f)) return Fail();
			UE_LOG(LogLakeside, Display, TEXT("TrashQA stage=%d elapsed=%.3f cleared=%d held=%d"),ProbeStage,Age-RenoStageAt,Item->IsCleared(),Item->IsHeld());
			if (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 14) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame=0; ++ProbeStage; return true;
		}

		bool TickTrashShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			struct FShotPose { FVector Loc; FVector Target; const TCHAR* Name; };
			static const FShotPose Poses[] = {
				{FVector(-185.0, -255.0, 145.0), FVector(-284.0, -158.0, 48.0), TEXT("trash_boxes")},
				{FVector(-250.0, 72.0, 130.0),   FVector(-365.0, 26.0, 56.0),   TEXT("trash_bag")},
				{FVector(-215.0, 95.0, 140.0),   FVector(-368.0, 150.0, 66.0),  TEXT("trash_bin")},
			};
			UWorld* World = PC->GetWorld();
			if (!bTrashChecked && World)
			{
				bTrashChecked = true;
				ALakesideTrashActor* Box1 = nullptr;
				ALakesideTrashBinActor* Bin = nullptr;
				for (TActorIterator<ALakesideTrashActor> It(World); It; ++It)
				{
					const FBox B = It->GetComponentsBoundingBox(true);
					const UStaticMesh* M = It->GetMeshComponent() ? It->GetMeshComponent()->GetStaticMesh() : nullptr;
					UE_LOG(LogLakeside, Display, TEXT("TrashCheck %s mesh=%s minZ=%.2f maxZ=%.2f size=%s preserveMat=%d"),
						*It->GetName(), M ? *M->GetName() : TEXT("None"), B.Min.Z, B.Max.Z, *B.GetSize().ToString(),
						It->bPreserveMeshMaterials ? 1 : 0);
					if (It->ActorHasTag(TEXT("M2_Trash_Box1"))) Box1 = *It;
				}
				for (TActorIterator<ALakesideTrashBinActor> It(World); It; ++It)
				{
					const FBox B = It->BinMesh ? It->BinMesh->Bounds.GetBox() : FBox(ForceInit);
					const UStaticMesh* M = It->BinMesh ? It->BinMesh->GetStaticMesh() : nullptr;
					UE_LOG(LogLakeside, Display, TEXT("BinCheck %s mesh=%s minZ=%.2f maxZ=%.2f size=%s dropZ=%.2f"),
						*It->GetName(), M ? *M->GetName() : TEXT("None"), B.Min.Z, B.Max.Z, *B.GetSize().ToString(),
						It->GetDropTargetLocation().Z);
					Bin = *It;
				}
				if (Box1 && Bin)
				{
					const FVector StartLoc = Box1->GetActorLocation();
					Box1->Grab(Pawn);
					const bool bHeldOk = Box1->IsHeld() && Pawn->GetHeldTrash() == Box1;
					Box1->ThrowFromCamera(Pawn, 600.0f);
					Box1->DepositIntoBin(Bin->GetDropTargetLocation());
					Box1->SetClearedInstant();
					const bool bClearOk = Box1->IsCleared() && Box1->IsHidden();
					Box1->ResetTrashState();
					const bool bResetOk = !Box1->IsCleared() && !Box1->IsHidden() && Box1->GetActorLocation().Equals(StartLoc, 0.5f);
					UE_LOG(LogLakeside, Display, TEXT("TrashFlow held=%d cleared=%d reset=%d"), bHeldOk ? 1 : 0, bClearOk ? 1 : 0, bResetOk ? 1 : 0);
					if (!bHeldOk || !bClearOk || !bResetOk)
					{
						UE_LOG(LogLakeside, Error, TEXT("TrashFlow failed"));
					}
				}
			}
			if (ProbeStage >= UE_ARRAY_COUNT(Poses)) return false;
			if (ProbeFrame == 0)
			{
				const FVector CamPos = Poses[ProbeStage].Loc;
				const float EyeOffset = Pawn->GetFirstPersonCamera() ? (Pawn->GetFirstPersonCamera()->GetComponentLocation().Z - Pawn->GetActorLocation().Z) : 64.0f;
				Pawn->SetActorLocation(FVector(CamPos.X, CamPos.Y, CamPos.Z - EyeOffset), false, nullptr, ETeleportType::TeleportPhysics);
				const FRotator Rot = (Poses[ProbeStage].Target - CamPos).Rotation();
				PC->SetControlRotation(Rot);
			}
			else if (ProbeFrame == 45)
			{
				UE_LOG(LogLakeside, Display, TEXT("TrashShot capture %s"), Poses[ProbeStage].Name);
				FScreenshotRequest::RequestScreenshot(true);
			}
			else if (ProbeFrame == 60)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				++ProbeStage;
				ProbeFrame = 0;
				if (ProbeStage >= UE_ARRAY_COUNT(Poses))
				{
					FPlatformMisc::RequestExit(false, TEXT("DisplayQA.TrashShot"));
					return false;
				}
				return true;
			}
			++ProbeFrame;
			return true;
		}

		bool TickLodgeShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			struct FShotPose { FVector Loc; FRotator Rot; const TCHAR* Name; };
			static const FShotPose Poses[] = {
				{FVector(-120.0, -120.0, 214.0), FRotator(-6.0, 175.0, 0.0), TEXT("lodge_to_lake")},
				{FVector(-250.0, -120.0, 214.0), FRotator(-8.0, 8.0, 0.0),   TEXT("lodge_living_east")},
			};
			if (ProbeStage >= UE_ARRAY_COUNT(Poses)) return false;
			if (ProbeFrame == 0)
			{
				Pawn->SetActorLocation(Poses[ProbeStage].Loc, false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(Poses[ProbeStage].Rot);
			}
			else if (ProbeFrame == 60)
			{
				UE_LOG(LogLakeside, Display, TEXT("LodgeShot capture %s"), Poses[ProbeStage].Name);
				FScreenshotRequest::RequestScreenshot(true);
			}
			else if (ProbeFrame == 75)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				++ProbeStage;
				ProbeFrame = 0;
				if (ProbeStage >= UE_ARRAY_COUNT(Poses))
				{
					FPlatformMisc::RequestExit(false, TEXT("DisplayQA.LodgeShot"));
					return false;
				}
				return true;
			}
			++ProbeFrame;
			return true;
		}

		bool TickBridgeProbe(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			static const FBridgeStage Stages[] = {
				{TEXT("epic_a"),      TEXT("3"), TEXT("1"), nullptr, true},
				{TEXT("high_fol_a"),  TEXT("2"), TEXT("1"), TEXT("r.Lumen.ScreenProbeGather.TwoSidedFoliageBackfaceDiffuse 1"), true},
				{TEXT("high_fol_b2"), TEXT("2"), TEXT("2"), TEXT("r.Lumen.ScreenProbeGather.TwoSidedFoliageBackfaceDiffuse 1"), true},
				{TEXT("high_fol_b"),  TEXT("2"), TEXT("1"), TEXT("r.Lumen.ScreenProbeGather.TwoSidedFoliageBackfaceDiffuse 1"), false},
				{TEXT("epic_b"),      TEXT("3"), TEXT("1"), nullptr, false},
			};
			UWorld* World = PC->GetWorld();
			if (!bProbePlaced)
			{
				const FVector2D Mid = FMath::Lerp(Trail[2], Trail[3], 0.35);
				FHitResult Hit;
				FCollisionQueryParams Params;
				Params.AddIgnoredActor(Pawn);
				const FVector Start(Mid.X, Mid.Y, 1600.0);
				const FVector End(Mid.X, Mid.Y, 200.0);
				const bool bHit = World->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params);
				const float HalfHeight = Pawn->GetSimpleCollisionHalfHeight();
				const FVector Target = bHit ? (Hit.Location + FVector(0, 0, HalfHeight + 2.0)) : FVector(Mid.X, Mid.Y, 860.0);
				const FVector LookDir(Trail[3] - Mid, 0);
				Pawn->SetActorLocation(Target, false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(LookDir.Rotation());
				UE_LOG(LogLakeside, Display, TEXT("BridgeProbe placed hit=%d loc=%s yaw=%.2f"), bHit ? 1 : 0, *Target.ToString(), LookDir.Rotation().Yaw);
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowUI 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.UnicodeOutput 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.Sort 0"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ThresholdPercent 0.25"));
				PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowEmptyQueues 0"));
				bProbePlaced = true;
				ProbeStage = 0;
				ProbeFrame = 0;
				return true;
			}
			if (ProbeStage >= UE_ARRAY_COUNT(Stages))
			{
				return false;
			}
			const FBridgeStage& Stage = Stages[ProbeStage];
			if (ProbeFrame == 0)
			{
				PC->ConsoleCommand(FString::Printf(TEXT("sg.GlobalIlluminationQuality %s"), Stage.GiQuality));
				PC->ConsoleCommand(FString::Printf(TEXT("r.Shadow.NaniteLODBias %s"), Stage.Bias));
				if (Stage.Extra)
				{
					TArray<FString> Cmds;
					FString(Stage.Extra).ParseIntoArray(Cmds, TEXT(";"), true);
					for (const FString& Cmd : Cmds)
					{
						PC->ConsoleCommand(Cmd);
					}
				}
				UE_LOG(LogLakeside, Display, TEXT("BridgeProbe stage=%s gi=%s bias=%s"), Stage.Name, Stage.GiQuality, Stage.Bias);
			}
			else if (ProbeFrame == 60)
			{
				CSV_EVENT_GLOBAL(TEXT("Probe_%s_Start"), Stage.Name);
			}
			else if (ProbeFrame == 180)
			{
				CSV_EVENT_GLOBAL(TEXT("Probe_%s_End"), Stage.Name);
				UE_LOG(LogLakeside, Display, TEXT("BridgeProbe ProfileGPU stage=%s"), Stage.Name);
				PC->ConsoleCommand(TEXT("ProfileGPU"));
			}
			else if (ProbeFrame == 188 && Stage.bShot)
			{
				FScreenshotRequest::RequestScreenshot(true);
				UE_LOG(LogLakeside, Display, TEXT("BridgeProbe screenshot stage=%s"), Stage.Name);
			}
			else if (ProbeFrame == 200)
			{
				++ProbeStage;
				ProbeFrame = 0;
				return ProbeStage < UE_ARRAY_COUNT(Stages);
			}
			++ProbeFrame;
			return true;
		}

		bool TickArrival(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			if (!HUD) return true;
			auto Tap = [PC](FKey K)
			{
				for (EInputEvent Event : {IE_Pressed, IE_Released})
					PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
						FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Shot = [](const FString& Name) { FScreenshotRequest::RequestScreenshot(Name, true, false); };
			if (HUD->IsOpeningIntroVisible())
			{
				if (Age < PageAt) return true;
				if (ProbeFrame == 0)
				{
					if (HUD->GetOpeningPage() != PageClicks)
						UE_LOG(LogLakeside, Error, TEXT("ArrivalQA intro page changed without a click"));
					Shot(FString::Printf(TEXT("arrival_page_%d"), PageClicks + 1));
					ProbeFrame = 1;
					PageAt = Age + 1.f;
					return true;
				}
				Tap(EKeys::LeftMouseButton);
				++PageClicks;
				ProbeFrame = 0;
				PageAt = Age + 1.f;
				return true;
			}
			if (TurnStart == 0)
			{
				if (PageClicks != 4) UE_LOG(LogLakeside, Error, TEXT("ArrivalQA expected four left clicks"));
				TurnStart = Age;
				UE_LOG(LogLakeside, Display, TEXT("ArrivalQA four left clicks unlocked walking"));
			}
			if (!bQuietWalkShot && Age - TurnStart > 6.f)
			{
				Shot(TEXT("arrival_quiet_walk"));
				bQuietWalkShot = true;
			}
			if (HUD->IsArrivalCallRinging() && !bCallSeen)
			{
				bCallSeen = true;
				CallSeenAt = Age;
				Shot(TEXT("arrival_ringing"));
				UE_LOG(LogLakeside, Display, TEXT("ArrivalQA call after %.2fs walk at %s"), Age - TurnStart, *Pawn->GetActorLocation().ToString());
			}
			if (bCallSeen)
			{
				const bool bAnswer = FParse::Param(FCommandLine::Get(), TEXT("AnswerCall"));
				const float Elapsed = Age - CallSeenAt;
				if (bAnswer && Elapsed > 2.f && HUD->IsArrivalCallRinging()) Tap(EKeys::M);
				if (Elapsed > (bAnswer ? 3.f : 16.f) && ProbeStage == 0)
				{
					if (HUD->IsArrivalCallRinging()) UE_LOG(LogLakeside, Error, TEXT("ArrivalQA ringtone did not stop"));
					Shot(bAnswer ? TEXT("arrival_answered") : TEXT("arrival_missed"));
					++ProbeStage;
				}
				if (Elapsed > 25.f && ProbeStage == 1)
				{
					Tap(EKeys::M);
					++ProbeStage;
				}
				if (Elapsed > 26.f && ProbeStage == 2)
				{ Shot(TEXT("arrival_chat")); ++ProbeStage; }
				if (Elapsed > 28.f)
				{
					UE_LOG(LogLakeside, Display, TEXT("ArrivalQA completed answer=%d"), bAnswer);
					FPlatformMisc::RequestExit(false);
					return false;
				}
				return true;
			}
			// Stop halfway and wait for the minimum adaptation time, rather than racing home.
			if (Pawn->GetActorLocation().X > -12200.f) return true;
			const FVector2D Here(Pawn->GetActorLocation());
			const FVector2D Offset = Trail[Index] - Here;
			if (Offset.Size() < 40.f) { ++Index; return true; }
			const FVector Dir(Offset.GetSafeNormal(), 0);
			PC->SetControlRotation(Dir.Rotation());
			Pawn->AddMovementInput(Dir);
			return true;
		}

		// One continuous new-journey run: mouse-clicked opening pages, turn back at the
		// spawn, walk the painted trail answering the arrival call while moving, open the
		// front and study doors, then accept the first commission at the study computer.
		// No teleports; outdoor legs steer along Trail, indoor legs reuse the A* walker.
		bool TickArrivalWalk(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto Fail = [&](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("ArrivalWalkQA failed stage=%d why=%s loc=%s"), ProbeStage, Why, *Pawn->GetActorLocation().ToString());
				FPlatformMisc::RequestExit(false, TEXT("ArrivalWalkQA.Failed"));
				return false;
			};
			if (!HUD || !Save || !Commission) return Fail(TEXT("missing hud or subsystems"));
			if (Age > 360.f) return Fail(TEXT("overall timeout"));
			auto Key = [PC](FKey K, EInputEvent E)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, E, FPlatformTime::Cycles64()));
			};
			auto TapNow = [&](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			auto Tap = [&](FKey K) { Held = K; Key(K, IE_Pressed); };
			auto NextStage = [&]()
			{
				++ProbeStage; ProbeFrame = 0; AWStageAt = Age; AWActionAt = Age;
				bRequestedShot = false; bFlowWalkInit = false; WalkPts.Reset();
			};
			auto ShotReady = [&](const TCHAR* Name) -> bool
			{
				if (!bRequestedShot)
				{
					FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
					bRequestedShot = true;
					return false;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return false;
				bRequestedShot = false;
				return true;
			};
			auto FacePoint = [&](const FVector& Pt)
			{
				PC->SetControlRotation((Pt - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			};
			auto StraightWalk = [&](const FVector& Target, float Tolerance) -> bool
			{
				const FVector Here = Pawn->GetActorLocation();
				if (FVector::Dist2D(Here, Target) <= Tolerance) return true;
				const FVector Dir = FVector(Target.X - Here.X, Target.Y - Here.Y, 0.f).GetSafeNormal();
				PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
				Pawn->AddMovementInput(Dir, 1.f);
				return false;
			};
			auto FindDoorNear = [&](const FVector& Approx) -> ALakesideDoorActor*
			{
				ALakesideDoorActor* BestD = nullptr; float BestDist = 1e12f;
				for (TActorIterator<ALakesideDoorActor> It(World); It; ++It)
				{
					const float Dist = FVector::Dist2D(It->GetActorLocation(), Approx);
					if (Dist < BestDist) { BestDist = Dist; BestD = *It; }
				}
				return BestDist < 160.f ? BestD : nullptr;
			};
			const FVector Loc = Pawn->GetActorLocation();
			if (bAWPrevSet && ProbeStage >= 2 && ProbeStage <= 3)
			{
				const float StepCm = FVector::Dist2D(Loc, AWPrevLoc);
				if (StepCm < 200.f) AWOutdoorCm += StepCm;
				if (Loc.X < -800.f) AWOutdoorMinZ = FMath::Min(AWOutdoorMinZ, static_cast<float>(Loc.Z));
			}
			AWPrevLoc = Loc; bAWPrevSet = true;
			if (ProbeStage == 0 && AWStageAt == 0.f) { AWStageAt = Age; PageAt = Age + 0.5f; }

			if (ProbeStage == 0)
			{
				if (Age - AWStageAt > 20.f) return Fail(TEXT("intro stage timeout"));
				if (!HUD->IsOpeningIntroVisible())
				{
					// The HUD activates the intro when it binds the pawn; give that a grace window.
					if (PageClicks == 0 && Age - AWStageAt < 10.f) return true;
					if (PageClicks != 4) return Fail(TEXT("intro did not take four clicks"));
					AWSpawnYaw = PC->GetControlRotation().Yaw;
					AWWalkStartAt = Age;
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA four left clicks unlocked walking at %s yaw=%.1f"), *Loc.ToString(), AWSpawnYaw);
					NextStage(); return true;
				}
				if (PageClicks == 0 && ProbeFrame == 0)
				{
					ProbeFrame = 1;
					if (!ShotReady(TEXT("arrivalwalk_00_page1"))) return true;
					PageAt = Age + 1.2f;
					return true;
				}
				if (bRequestedShot && !ShotReady(TEXT("arrivalwalk_00_page1"))) return true;
				if (Age < PageAt) return true;
				if (HUD->GetOpeningPage() != PageClicks) return Fail(TEXT("intro page changed without a click"));
				TapNow(EKeys::LeftMouseButton);
				++PageClicks; ProbeFrame = 0; PageAt = Age + 0.8f;
				return true;
			}
			if (ProbeStage == 1)
			{
				if (Age - AWStageAt > 8.f) return Fail(TEXT("spawn turn-back stage timeout"));
				PC->SetControlRotation(FRotator(0.f, AWSpawnYaw + 180.f, 0.f));
				if (!ShotReady(TEXT("arrivalwalk_01_spawn_sea"))) return true;
				if (Age - AWStageAt < 1.2f) return true;
				Index = 0; Best = DBL_MAX; LastProgress = Age;
				NextStage(); return true;
			}
			if (ProbeStage == 2)
			{
				if (HUD->IsArrivalCallRinging() && !bAWAnswered)
				{
					if (AWCallAt == 0.f)
					{
						AWCallAt = Age;
						UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA ringing after %.2fs walk at %s"), Age - AWWalkStartAt, *Loc.ToString());
						FScreenshotRequest::RequestScreenshot(TEXT("arrivalwalk_03_ringing"), true, false);
					}
					if (Age - AWCallAt > 12.f) return Fail(TEXT("arrival call not answered in window"));
					// Press M, then confirm on the game side that ringing stopped before
					// counting the call as answered; retry while the ring window lasts.
					if (AWAnswerAt == 0.f && Age - AWCallAt > 2.f) { TapNow(EKeys::M); AWAnswerAt = Age; }
					else if (AWAnswerAt > 0.f && Age - AWAnswerAt > 1.f) { TapNow(EKeys::M); AWAnswerAt = Age; }
				}
				else if (!bAWAnswered && AWAnswerAt > 0.f && !HUD->IsDeviceOpen())
				{
					bAWAnswered = true; AWAnswerAt = Age; AWAnswerLoc = Loc;
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA answered while walking at %s"), *Loc.ToString());
				}
				if (bAWAnswered && !bAWAnswerMoveDone && Age - AWAnswerAt > 3.5f)
				{
					bAWAnswerMoveDone = true;
					AWAnswerMoveCm = FVector::Dist2D(Loc, AWAnswerLoc);
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA moved %.0fcm in 3.5s after answering at %s"), AWAnswerMoveCm, *Loc.ToString());
				}
				if (bAWAnswered && !bAWCallShot && Age - AWAnswerAt > 8.f)
				{
					bAWCallShot = true;
					FScreenshotRequest::RequestScreenshot(TEXT("arrivalwalk_04_call_walk"), true, false);
				}
				if (!bQuietWalkShot && Age - AWWalkStartAt > 6.f)
				{
					bQuietWalkShot = true;
					FScreenshotRequest::RequestScreenshot(TEXT("arrivalwalk_02_quiet_walk"), true, false);
				}
				if (Index >= 10) { NextStage(); return true; }
				const FVector2D Offset = Trail[Index] - FVector2D(Loc);
				const float Dist = static_cast<float>(Offset.Size());
				if (Dist < Best - 8.f) { Best = Dist; LastProgress = Age; }
				if (Age - LastProgress > 5.f) return Fail(TEXT("trail blocked"));
				if (Dist < 30.f)
				{
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA reached trail %d at %s time=%.2f"), Index, *Loc.ToString(), Age - AWWalkStartAt);
					if (Index == 2) FScreenshotRequest::RequestScreenshot(TEXT("arrivalwalk_05_bridge_approach"), true, false);
					++Index; Best = DBL_MAX; LastProgress = Age;
					return true;
				}
				if (Index == 6 && !bAWRevealShot && Dist < 900.f)
				{
					bAWRevealShot = true;
					FScreenshotRequest::RequestScreenshot(TEXT("arrivalwalk_06_reveal"), true, false);
				}
				const FVector Dir(Offset.GetSafeNormal(), 0);
				PC->SetControlRotation(Dir.Rotation());
				Pawn->AddMovementInput(Dir);
				return true;
			}
			if (ProbeStage == 3)
			{
				if (Age - AWStageAt > 12.f) return Fail(TEXT("front door stage timeout"));
				if (!FlowFrontDoor.IsValid()) FlowFrontDoor = FindDoorNear(FVector(-410, -120, 37));
				auto* Door = FlowFrontDoor.Get();
				if (!Door) { if (Age - AWStageAt > 5.f) return Fail(TEXT("missing front door")); return true; }
				if (Door->IsOpen())
				{
					if (!ShotReady(TEXT("arrivalwalk_07_front_door"))) return true;
					if (Age - AWActionAt < 0.6f) return true;
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA front door open at %s"), *Loc.ToString());
					NextStage(); return true;
				}
				if (Pawn->GetInteractComponent()->GetFocusedActor() != Door
					&& FVector::Dist2D(Loc, FVector(-470, -120, 36)) > 25.f)
				{
					if (!StraightWalk(FVector(-470, -120, 36), 25.f)) return true;
				}
				FacePoint(Door->GetComponentsBoundingBox(false).GetCenter());
				if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - AWActionAt >= 0.8f) { Tap(EKeys::E); AWActionAt = Age; }
				return true;
			}
			if (ProbeStage == 4)
			{
				if (!StraightWalk(FVector(-245, -120, 36), 25.f)) { if (Age - AWStageAt > 12.f) return Fail(TEXT("enter front doorway timeout")); return true; }
				NextStage(); return true;
			}
			if (ProbeStage == 5)
			{
				if (Age - AWStageAt > 30.f) return Fail(TEXT("walk to study door stage timeout"));
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				const int32 R = WalkToward(PC, Pawn, FVector(0, 0, 36), Indoor, 20.f, 0, 20.f);
				if (R < 0) return Fail(TEXT("walk to study door"));
				if (R == 1) NextStage();
				return true;
			}
			if (ProbeStage == 6)
			{
				if (Age - AWStageAt > 10.f) return Fail(TEXT("study door stage timeout"));
				if (!FlowStudyDoor.IsValid()) FlowStudyDoor = FindDoorNear(FVector(60, 0, 37));
				auto* Door = FlowStudyDoor.Get();
				if (!Door) { if (Age - AWStageAt > 5.f) return Fail(TEXT("missing study door")); return true; }
				if (Door->IsOpen())
				{
					if (Age - AWActionAt < 0.6f) return true;
					UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA study door open at %s"), *Loc.ToString());
					NextStage(); return true;
				}
				FacePoint(Door->GetComponentsBoundingBox(false).GetCenter());
				if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - AWActionAt >= 0.8f) { Tap(EKeys::E); AWActionAt = Age; }
				if (Age - AWStageAt > 10.f) return Fail(TEXT("study door did not open"));
				return true;
			}
			if (ProbeStage == 7)
			{
				if (Age - AWStageAt > 30.f) return Fail(TEXT("walk through study door stage timeout"));
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				const int32 R = WalkToward(PC, Pawn, FVector(130, 0, 36), Indoor, 20.f, 0, 20.f);
				if (R < 0) return Fail(TEXT("walk through study door"));
				if (R == 1) NextStage();
				return true;
			}
			if (ProbeStage == 8)
			{
				if (Age - AWStageAt > 30.f) return Fail(TEXT("walk to study desk stage timeout"));
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				const int32 R = WalkToward(PC, Pawn, FVector(195, -60, 36), Indoor, 20.f, 0, 45.f);
				if (R < 0) return Fail(TEXT("walk to study desk"));
				if (R == 1) NextStage();
				return true;
			}
			if (ProbeStage == 9)
			{
				if (Age - AWStageAt > 10.f) return Fail(TEXT("at desk stage timeout"));
				FacePoint(FVector(342, 42, 110));
				if (Age - AWStageAt < 0.8f) return true;
				if (Commission->GetState() != ELakesideCommissionState::NotAccepted || Save->GetBalance() != 160) return Fail(TEXT("state at desk"));
				if (!ShotReady(TEXT("arrivalwalk_08_at_desk"))) return true;
				const FString Guide = HUD->GetCommissionNextAction(false);
				UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA at desk tracker=%d guide=%s loc=%s"), HUD->IsQuestTrackerVisible(), *Guide, *Loc.ToString());
				if (Guide != TEXT("去书房电脑看老顾的委托邮件")) return Fail(TEXT("guide at desk"));
				if (!HUD->IsQuestTrackerVisible()) return Fail(TEXT("quest tracker hidden at desk"));
				NextStage(); return true;
			}
			if (ProbeStage == 10)
			{
				if (Age - AWStageAt > 8.f) return Fail(TEXT("open computer stage timeout"));
				FacePoint(FVector(342, 42, 110));
				if (!HUD->IsDesktopOpen())
				{
					if (Age - AWActionAt >= 0.4f) { Tap(EKeys::F); AWActionAt = Age; }
					if (Age - AWStageAt > 6.f) return Fail(TEXT("F open computer timeout"));
					return true;
				}
				if (HUD->GetOsPageIndex() != 0) return Fail(TEXT("computer did not open on mail page"));
				if (!ShotReady(TEXT("arrivalwalk_09_mail_open"))) return true;
				NextStage(); return true;
			}
			if (ProbeStage == 11)
			{
				if (Age - AWStageAt > 8.f) return Fail(TEXT("accept commission stage timeout"));
				FacePoint(FVector(342, 42, 110));
				if (Commission->GetState() != ELakesideCommissionState::Accepted)
				{
					if (Age - AWActionAt >= 0.4f) { Tap(EKeys::Enter); AWActionAt = Age; }
					if (Age - AWStageAt > 6.f) return Fail(TEXT("Enter accept commission timeout"));
					return true;
				}
				if (Save->GetBalance() != 160) return Fail(TEXT("balance changed on accept"));
				if (!ShotReady(TEXT("arrivalwalk_10_mail_accepted"))) return true;
				NextStage(); return true;
			}
			if (ProbeStage == 12)
			{
				if (Age - AWStageAt > 8.f) return Fail(TEXT("close computer stage timeout"));
				if (HUD->IsDesktopOpen())
				{
					if (Age - AWActionAt >= 0.4f) { Tap(EKeys::F); AWActionAt = Age; }
					if (Age - AWStageAt > 6.f) return Fail(TEXT("F close computer timeout"));
					return true;
				}
				if (PC->bShowMouseCursor || PC->IsMoveInputIgnored()) return Fail(TEXT("input not restored after computer"));
				NextStage(); return true;
			}
			if (ProbeStage == 13)
			{
				if (!StraightWalk(FVector(110, -40, 36), 30.f))
				{
					if (Age - AWStageAt > 8.f) return Fail(TEXT("walk after computer timeout"));
					return true;
				}
				UE_LOG(LogLakeside, Display, TEXT("ArrivalWalkQA complete walkSeconds=%.1f outdoorCm=%.0f outdoorMinZ=%.1f ringAfterSeconds=%.1f answerMoveCm=%.0f balance=%d state=%d"),
					Age - AWWalkStartAt, AWOutdoorCm, AWOutdoorMinZ, AWCallAt > 0.f ? AWCallAt - AWWalkStartAt : -1.f, AWAnswerMoveCm, Save->GetBalance(), int32(Commission->GetState()));
				FPlatformMisc::RequestExit(false);
				return false;
			}
			return Fail(TEXT("invalid stage"));
		}

		// Real collision walk helpers: ground trace plus capsule overlap/sweep, then character AddMovementInput.
		bool FlowGroundAt(UWorld* World, ALakesideCharacter* Pawn, float X, float Y, int32 Mode, float& OutZ) const
		{
			FHitResult Hit;
			FCollisionQueryParams Q(SCENE_QUERY_STAT(OrderFlowGround), false, Pawn);
			const float Top = Mode == 0 ? 245.f : 300.f;
			const float Bot = Mode == 0 ? 20.f : -200.f;
			if (!World->LineTraceSingleByChannel(Hit, FVector(X, Y, Top), FVector(X, Y, Bot), ECC_Pawn, Q)) return false;
			OutZ = static_cast<float>(Hit.ImpactPoint.Z);
			if (Mode == 0) return Hit.ImpactNormal.Z >= 0.9f && OutZ >= 33.f && OutZ <= 39.f;
			if (Mode == 3) return Hit.ImpactNormal.Z >= 0.85f && OutZ >= 7.f && OutZ <= 42.f;
			return Hit.ImpactNormal.Z >= 0.72f && OutZ > -115.f && OutZ < 400.f;
		}

		bool FlowCapsuleFree(UWorld* World, ALakesideCharacter* Pawn, float X, float Y, float Z) const
		{
			FCollisionQueryParams Q(SCENE_QUERY_STAT(OrderFlowWalk), false, Pawn);
			return !World->OverlapBlockingTestByChannel(FVector(X, Y, Z + 86.f), FQuat::Identity, ECC_Pawn,
				FCollisionShape::MakeCapsule(30.f, 83.f), Q);
		}

		// Ground point plus capsule clearance allowing a step-up within the character MaxStepHeight (35cm).
		bool FlowStandAt(UWorld* World, ALakesideCharacter* Pawn, float X, float Y, int32 Mode, float& OutZ) const
		{
			float Z = 0.f;
			if (!FlowGroundAt(World, Pawn, X, Y, Mode, Z)) return false;
			if (FlowCapsuleFree(World, Pawn, X, Y, Z)) { OutZ = Z; return true; }
			if (FlowCapsuleFree(World, Pawn, X, Y, Z + 26.f)) { OutZ = Z + 26.f; return true; }
			return false;
		}

		bool FlowStraightOk(UWorld* World, ALakesideCharacter* Pawn, const FVector& A, const FVector& B, int32 Mode) const
		{
			const float Len = FVector::Dist2D(A, B);
			if (Len < 1.f) return true;
			if (Len > 1400.f) return false;
			float PrevZ = static_cast<float>(A.Z);
			for (float S = 30.f; S < Len; S += 35.f)
			{
				const float T = S / Len;
				const float X = static_cast<float>(A.X + (B.X - A.X) * T);
				const float Y = static_cast<float>(A.Y + (B.Y - A.Y) * T);
				float Z = 0.f;
				if (!FlowStandAt(World, Pawn, X, Y, Mode, Z) || FMath::Abs(Z - PrevZ) > 28.f) return false;
				PrevZ = Z;
			}
			return true;
		}

		bool BuildFlowPath(UWorld* World, ALakesideCharacter* Pawn, const FVector& Start, const FVector& Goal,
			FBox Bounds, float Cell, int32 Mode, TArray<FVector>& OutPts)
		{
			OutPts.Reset();
			const int32 NX = FMath::Clamp(FMath::CeilToInt((Bounds.Max.X - Bounds.Min.X) / Cell) + 1, 2, 260);
			const int32 NY = FMath::Clamp(FMath::CeilToInt((Bounds.Max.Y - Bounds.Min.Y) / Cell) + 1, 2, 260);
			TArray<float> NodeZ; NodeZ.Init(0.f, NX * NY);
			TArray<uint8> NodeState; NodeState.Init(0, NX * NY); // 0 unknown, 1 ok, 2 blocked
			FCollisionQueryParams Q(SCENE_QUERY_STAT(OrderFlowWalk), false, Pawn);
			auto Eval = [&](int32 X, int32 Y) -> bool
			{
				const int32 I = X * NY + Y;
				if (NodeState[I] != 0) return NodeState[I] == 1;
				const float Wx = static_cast<float>(Bounds.Min.X) + X * Cell;
				const float Wy = static_cast<float>(Bounds.Min.Y) + Y * Cell;
				float Z = 0.f;
				const bool bOk = FlowStandAt(World, Pawn, Wx, Wy, Mode, Z);
				NodeZ[I] = Z; NodeState[I] = bOk ? 1 : 2;
				return bOk;
			};
			auto CellXY = [&](const FVector& P) { return FIntPoint(
				FMath::Clamp(FMath::RoundToInt((P.X - Bounds.Min.X) / Cell), 0, NX - 1),
				FMath::Clamp(FMath::RoundToInt((P.Y - Bounds.Min.Y) / Cell), 0, NY - 1)); };
			auto NearestOk = [&](FIntPoint C) -> FIntPoint
			{
				if (Eval(C.X, C.Y)) return C;
				for (int32 R = 1; R <= 4; ++R)
					for (int32 DX = -R; DX <= R; ++DX)
						for (int32 DY = -R; DY <= R; ++DY)
							if ((FMath::Abs(DX) == R || FMath::Abs(DY) == R) && C.X + DX >= 0 && C.X + DX < NX && C.Y + DY >= 0 && C.Y + DY < NY && Eval(C.X + DX, C.Y + DY))
								return FIntPoint(C.X + DX, C.Y + DY);
				return FIntPoint(-1, -1);
			};
			auto CanEdge = [&](int32 AX, int32 AY, int32 BX, int32 BY) -> bool
			{
				if (BX < 0 || BX >= NX || BY < 0 || BY >= NY || !Eval(BX, BY)) return false;
				const float ZA = NodeZ[AX * NY + AY], ZB = NodeZ[BX * NY + BY];
				if (FMath::Abs(ZA - ZB) > 34.f) return false;
				const float XA = static_cast<float>(Bounds.Min.X) + AX * Cell, YA = static_cast<float>(Bounds.Min.Y) + AY * Cell;
				const float XB = static_cast<float>(Bounds.Min.X) + BX * Cell, YB = static_cast<float>(Bounds.Min.Y) + BY * Cell;
				float MidZ = 0.f;
				if (!FlowStandAt(World, Pawn, 0.5f * (XA + XB), 0.5f * (YA + YB), Mode, MidZ) || FMath::Abs(MidZ - 0.5f * (ZA + ZB)) > 24.f) return false;
				return true;
			};

			const FIntPoint StartC = NearestOk(CellXY(Start));
			const FIntPoint GoalC = NearestOk(CellXY(Goal));
			if (StartC.X < 0 || GoalC.X < 0) return false;
			const int32 StartI = StartC.X * NY + StartC.Y, GoalI = GoalC.X * NY + GoalC.Y;
			const int32 N = NX * NY;
			TArray<float> G; G.Init(1e20f, N);
			TArray<int32> Parent; Parent.Init(-1, N);
			TArray<uint8> Closed; Closed.Init(0, N);
			TArray<int32> Open;
			auto H = [&](int32 X, int32 Y) {
				const float DX = FMath::Abs(static_cast<float>(X - GoalC.X)), DY = FMath::Abs(static_cast<float>(Y - GoalC.Y));
				return (FMath::Max(DX, DY) + 0.4142f * FMath::Min(DX, DY)) * Cell;
			};
			G[StartI] = 0.f; Open.Add(StartI);
			const int32 Dirs[8][2] = {{1,0},{-1,0},{0,1},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}};
			bool bFound = StartI == GoalI;
			while (Open.Num() > 0 && !bFound)
			{
				int32 BestK = 0;
				float BestF = 1e30f;
				for (int32 K = 0; K < Open.Num(); ++K)
				{
					const int32 Cur = Open[K];
					const float F = G[Cur] + H(Cur / NY, Cur % NY);
					if (F < BestF) { BestF = F; BestK = K; }
				}
				const int32 Cur = Open[BestK]; Open.RemoveAtSwap(BestK);
				if (Closed[Cur]) continue;
				Closed[Cur] = 1;
				if (Cur == GoalI) { bFound = true; break; }
				const int32 CX = Cur / NY, CY = Cur % NY;
				for (const auto& D : Dirs)
				{
					const int32 BX = CX + D[0], BY = CY + D[1];
					if (BX < 0 || BX >= NX || BY < 0 || BY >= NY) continue;
					const int32 BI = BX * NY + BY;
					if (Closed[BI]) continue;
					if (D[0] != 0 && D[1] != 0 && (!Eval(CX + D[0], CY) || !Eval(CX, CY + D[1]))) continue;
					if (!CanEdge(CX, CY, BX, BY)) continue;
					const float NG = G[Cur] + (D[0] != 0 && D[1] != 0 ? 1.4142f : 1.f) * Cell;
					if (NG < G[BI]) { G[BI] = NG; Parent[BI] = Cur; Open.Add(BI); }
				}
			}
			if (!bFound && StartI != GoalI)
			{
				int32 MinCX = NX, MinCY = NY, MaxCX = -1, MaxCY = -1, ClosedCount = 0, FreeEvalCount = 0;
				for (int32 S = 0; S < NodeState.Num(); ++S) if (NodeState[S] == 1) ++FreeEvalCount;
				for (int32 I = 0; I < N; ++I)
					if (Closed[I]) { ++ClosedCount; MinCX = FMath::Min(MinCX, I / NY); MaxCX = FMath::Max(MaxCX, I / NY); MinCY = FMath::Min(MinCY, I % NY); MaxCY = FMath::Max(MaxCY, I % NY); }
				UE_LOG(LogLakeside, Error, TEXT("OrderFlowQA AStar frontier closed=%d freeEval=%d/%d startCell=(%d,%d) goalCell=(%d,%d) boxCells=(%d,%d)-(%d,%d) mode=%d"),
					ClosedCount, FreeEvalCount, NodeState.Num(), StartC.X, StartC.Y, GoalC.X, GoalC.Y, MinCX, MinCY, MaxCX, MaxCY, Mode);
				return false;
			}
			TArray<FVector> Chain;
			if (StartI != GoalI)
			{
				for (int32 Cur = GoalI; Cur != -1; Cur = Parent[Cur])
				{
					const int32 CX = Cur / NY, CY = Cur % NY;
					Chain.Add(FVector(static_cast<float>(Bounds.Min.X) + CX * Cell, static_cast<float>(Bounds.Min.Y) + CY * Cell, NodeZ[Cur]));
					if (Cur == StartI) break;
				}
				const FVector ExpectedStart(static_cast<float>(Bounds.Min.X) + StartC.X * Cell, static_cast<float>(Bounds.Min.Y) + StartC.Y * Cell, Chain.Num() ? Chain.Last().Z : 0.f);
				if (Chain.Num() == 0 || !Chain.Last().Equals(ExpectedStart, 0.5f)) return false;
				Algo::Reverse(Chain);
			}
			Chain.Insert(FVector(Start.X, Start.Y, NodeZ[StartI]), 0);
			if (FlowStraightOk(World, Pawn, Chain.Last(), FVector(Goal.X, Goal.Y, NodeZ[GoalI]), Mode))
				Chain.Add(FVector(Goal.X, Goal.Y, NodeZ[GoalI]));
			for (int32 Cur = 0; Cur < Chain.Num() - 1;)
			{
				int32 BestJ = Cur + 1;
				for (int32 J = FMath::Min(Chain.Num() - 1, Cur + 20); J > Cur + 1; --J)
					if (FlowStraightOk(World, Pawn, Chain[Cur], Chain[J], Mode)) { BestJ = J; break; }
				OutPts.Add(Chain[BestJ]);
				Cur = BestJ;
			}
			return OutPts.Num() > 0;
		}

		int32 WalkToward(APlayerController* PC, ALakesideCharacter* Pawn, const FVector& Target,
			FBox Bounds, float Cell, int32 Mode, float Tolerance, bool bSprint = false)
		{
			if (bSprint && !bFlowSprintDown)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), EKeys::LeftShift, IE_Pressed, FPlatformTime::Cycles64()));
				bFlowSprintDown = true;
			}
			else if (!bSprint && bFlowSprintDown)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), EKeys::LeftShift, IE_Released, FPlatformTime::Cycles64()));
				bFlowSprintDown = false;
			}
			if (!bFlowWalkInit || !WalkGoal.Equals(Target, 1.f))
			{
				bFlowWalkInit = true;
				WalkGoal = Target; WalkBounds = Bounds; WalkCell = Cell; WalkMode = Mode; WalkTolerance = Tolerance;
				WalkIdx = 0; WalkRepaths = 0; WalkBestDist = 1e20f; WalkProgressAt = Age;
				if (!BuildFlowPath(PC->GetWorld(), Pawn, Pawn->GetActorLocation(), Target, Bounds, Cell, Mode, WalkPts))
				{
					UE_LOG(LogLakeside, Error, TEXT("OrderFlowQA path not found from %s to %s"), *Pawn->GetActorLocation().ToString(), *Target.ToString());
					return -1;
				}
			}
			const FVector Here = Pawn->GetActorLocation();
			while (WalkIdx < WalkPts.Num() - 1 && FVector::Dist2D(Here, WalkPts[WalkIdx]) < FMath::Max(28.f, Cell * 0.6f)) ++WalkIdx;
			const FVector AimPt = WalkPts[WalkIdx];
			const float D = FVector::Dist2D(Here, AimPt);
			if (WalkIdx == WalkPts.Num() - 1 && (FVector::Dist2D(Here, Target) < Tolerance || D < FMath::Max(Tolerance, Cell * 0.55f))) return 1;
			if (D < WalkBestDist - 12.f) { WalkBestDist = D; WalkProgressAt = Age; }
			if (Age - WalkProgressAt > 3.0f)
			{
				++WalkRepaths;
				WalkProgressAt = Age; WalkBestDist = 1e20f; WalkIdx = 0;
				UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA repath %d at %s"), WalkRepaths, *Here.ToString());
				if (WalkRepaths > 4 || !BuildFlowPath(PC->GetWorld(), Pawn, Here, Target, WalkBounds, WalkCell, WalkMode, WalkPts)) return -1;
			}
			const FVector Dir = FVector(AimPt.X - Here.X, AimPt.Y - Here.Y, 0.f).GetSafeNormal();
			PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
			Pawn->AddMovementInput(Dir, 1.f);
			return 0;
		}

		bool bHomeExtrasShot = false;
		bool bExtrasPendingShot = false;
		bool bExtrasActed = false;
		float ExtrasAt = 0.f;
		float ExtrasActAt = 0.f;
		float ExtrasMaxX = -1e20f;
		float ExtrasMinX = 1e20f;
		int32 ExtrasSeg = 0;
		float ExtrasBestDist = 1e20f;
		float ExtrasProgressAt = 0.f;
		float ExtrasShotWaitAt = 0.f;
		TMap<FString, float> ExtrasInit;
		bool bExtrasMidSampled = false;
		bool bExtrasReversed = false;
		float ExtrasMidFactor = -1.f;
		float ExtrasMidPitch = 0.f;
		float ExtrasOnPitch = 0.f;
		float ExtrasOffPitch = 0.f;
		float ExtrasPorchOnPitch = 0.f;
		int32 ExtrasFadeAttempts = 0;
		int32 ExtrasRetrySeg = 0;
		float ExtrasReverseFactor = -1.f;
		float ExtrasReversePitch = 0.f;
		bool bExtrasRecoverySampled = false;

		bool TickHomeExtrasShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto Fail = [this](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("HomeExtrasQA failed stage=%d reason=%s"), ProbeStage, Why);
				FPlatformMisc::RequestExit(false, TEXT("HomeExtrasQA.Failed"));
				return false;
			};
			if (!Save || !Pawn || !Pawn->GetFirstPersonCamera() || !Pawn->GetInteractComponent()) return Fail(TEXT("missing pawn/save"));
			auto Key = [PC](FKey K, EInputEvent Event) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto TapE = [&]() { Key(EKeys::E, IE_Pressed); Key(EKeys::E, IE_Released); };
			auto CamLoc = [&]() { return Pawn->GetFirstPersonCamera()->GetComponentLocation(); };
			auto AimAt = [&](const FVector& Target) { PC->SetControlRotation((Target - CamLoc()).Rotation()); };
			auto Focused = [&]() { return Pawn->GetInteractComponent()->GetFocusedActor(); };
			auto PromptHas = [&](const TCHAR* Sub) { return Pawn->GetInteractComponent()->GetFocusedPrompt().ToString().Contains(Sub); };
			auto Advance = [&](bool bShot) {
				UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA stage=%d ok loc=%s prompt=%s"),
					ProbeStage, *Pawn->GetActorLocation().ToString(), *Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
				++ProbeStage; ProbeFrame = 0; bExtrasActed = false; ExtrasAt = Age; ExtrasActAt = 0.f;
				ExtrasSeg = 0; ExtrasBestDist = 1e20f; ExtrasProgressAt = Age;
				bExtrasMidSampled = false; bExtrasReversed = false; ExtrasMidFactor = -1.f;
				ExtrasFadeAttempts = 0; ExtrasRetrySeg = 0; ExtrasReverseFactor = -1.f; bExtrasRecoverySampled = false;
				if (bShot) { FScreenshotRequest::RequestScreenshot(true); bExtrasPendingShot = true; ExtrasShotWaitAt = Age; }
				return true;
			};
			auto FindSwitch = [&](const TCHAR* Label) -> ALakesideLightActor* {
				for (TActorIterator<ALakesideLightActor> It(World); It; ++It)
					if (MatchesActorLabelOrName(*It, Label)) return *It;
				return nullptr;
			};
			auto FindSeat = [&]() -> ALakesideSeatActor* {
				for (TActorIterator<ALakesideSeatActor> It(World); It; ++It)
					if (MatchesActorLabelOrName(*It, TEXT("Seat_TerraceBench"))) return *It;
				return nullptr;
			};
			auto FindDoorBack = [&]() -> ALakesideDoorActor* {
				ALakesideDoorActor* Best = nullptr; double BestD = 1e20;
				for (TActorIterator<ALakesideDoorActor> It(World); It; ++It)
				{
					const double D = FVector::DistSquared(It->GetActorLocation(), FVector(410, 495, 36));
					if (D < BestD) { BestD = D; Best = *It; }
				}
				return Best;
			};
			auto LightIntensity = [&](const TCHAR* Label) -> float {
				for (TActorIterator<ALight> It(World); It; ++It)
					if (MatchesActorLabelOrName(*It, Label))
						if (ULightComponent* Comp = It->GetLightComponent()) return Comp->Intensity;
				return -1.f;
			};
			auto StandTeleport = [&](float X, float Y) -> bool {
				const int32 Modes[2] = {0, 3};
				for (int32 Mode : Modes)
				{
					float GroundZ = 0.f;
					if (FlowStandAt(World, Pawn, X, Y, Mode, GroundZ))
					{
						Pawn->SetActorLocation(FVector(X, Y, GroundZ + 88.f), false, nullptr, ETeleportType::TeleportPhysics);
						return true;
					}
				}
				return false;
			};
			auto InteriorLabelsRestored = [&]() {
				const TCHAR* Labels[] = {TEXT("CABIN_Light_0"), TEXT("CABIN_Light_1"), TEXT("CABIN_Light_2"), TEXT("CABIN_Light_Bedroom"), TEXT("CABIN_Light_Study")};
				for (const TCHAR* Label : Labels)
				{
					const float* Init = ExtrasInit.Find(FString(Label));
					if (!Init || FMath::Abs(LightIntensity(Label) - *Init) > 1.f) return false;
				}
				return true;
			};
			if (bExtrasPendingShot)
			{
				if (FScreenshotRequest::IsScreenshotRequested() && Age - ExtrasShotWaitAt < 15.f) return true;
				bExtrasPendingShot = false;
				return true;
			}
			if (ProbeStage >= 12)
			{
				UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA completed doorback switches seat"));
				FPlatformMisc::RequestExit(false, TEXT("HomeExtrasQA.Done"));
				return false;
			}
			++ProbeFrame;
			const float StageLimit = (ProbeStage == 9 || ProbeStage == 10) ? 60.f : 25.f;
			if (Age - ExtrasAt > StageLimit) return Fail(TEXT("timeout"));

			if (ProbeStage == 0)
			{
				if (ProbeFrame > 1) return true;
				Save->ResetSaveData();
				auto* SwInt = FindSwitch(TEXT("Switch_Interior"));
				auto* SwPorch = FindSwitch(TEXT("Switch_Porch"));
				auto* Seat = FindSeat();
				auto* DoorBack = FindDoorBack();
				if (!SwInt || !SwPorch || !Seat || !DoorBack) return Fail(TEXT("actor missing"));
				if (!SwInt->IsLightOn() || !SwPorch->IsLightOn()) return Fail(TEXT("switches start off"));
				if (SwInt->IsTransitioning() || SwPorch->IsTransitioning()) return Fail(TEXT("switches not snapped at load"));
				if (FMath::Abs(SwInt->GetCurrentIntensityFactor() - 1.f) > 0.001f) return Fail(TEXT("interior factor not snapped on at load"));
				ExtrasOnPitch = SwInt->GetTogglePitchDegrees();
				ExtrasPorchOnPitch = SwPorch->GetTogglePitchDegrees();
				if (DoorBack->IsOpen()) return Fail(TEXT("back door starts open"));
				const TCHAR* Labels[] = {TEXT("CABIN_Light_0"), TEXT("CABIN_Light_1"), TEXT("CABIN_Light_2"), TEXT("CABIN_Light_Bedroom"), TEXT("CABIN_Light_Study"), TEXT("PorchLight")};
				for (const TCHAR* Label : Labels)
				{
					const float V = LightIntensity(Label);
					if (V <= 0.f) return Fail(TEXT("initial light intensity missing"));
					ExtrasInit.Add(FString(Label), V);
				}
				if (!StandTeleport(-306.f, -188.f)) return Fail(TEXT("interior switch station blocked"));
				return Advance(false);
			}
			if (ProbeStage == 1)
			{
				auto* SwInt = FindSwitch(TEXT("Switch_Interior"));
				if (!SwInt) return Fail(TEXT("interior switch missing"));
				AimAt(SwInt->GetActorLocation());
				if (ExtrasSeg == 2)
				{
					// Retry loop-back after a frame gap skipped the sample window: return to on, then fade again.
					if (!bExtrasActed && Focused() == SwInt) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
					if (bExtrasActed && Age - ExtrasActAt > 0.4f)
					{
						if (!SwInt->IsLightOn() || SwInt->IsTransitioning()) return Fail(TEXT("interior retry back-on failed"));
						ExtrasSeg = 0; bExtrasActed = false; ExtrasActAt = 0.f;
					}
					return true;
				}
				if (!bExtrasActed && Focused() == SwInt) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && !bExtrasMidSampled)
				{
					const float* Init0 = ExtrasInit.Find(TEXT("CABIN_Light_0"));
					const float I0 = LightIntensity(TEXT("CABIN_Light_0"));
					if (Init0 && *Init0 > 0.f && I0 > 0.01f)
					{
						const float FactorNow = I0 / (*Init0);
						if (FactorNow > 0.05f && FactorNow < 0.95f)
						{
							bExtrasMidSampled = true; ExtrasMidFactor = FactorNow; ExtrasMidPitch = SwInt->GetTogglePitchDegrees();
						}
					}
				}
				if (bExtrasActed && Age - ExtrasActAt > 0.4f)
				{
					if (!bExtrasMidSampled)
					{
						if (ExtrasFadeAttempts == 0) { ExtrasFadeAttempts = 1; ExtrasSeg = 2; bExtrasActed = false; ExtrasActAt = 0.f; return true; }
						return Fail(TEXT("interior fade mid sample missing after retry"));
					}
					if (SwInt->IsLightOn()) return Fail(TEXT("interior switch stayed on"));
					if (SwInt->IsTransitioning()) return Fail(TEXT("interior still transitioning"));
					if (FMath::Abs(SwInt->GetCurrentIntensityFactor()) > 0.001f) return Fail(TEXT("interior factor residual"));
					ExtrasOffPitch = SwInt->GetTogglePitchDegrees();
					if (FMath::Abs(ExtrasOffPitch - ExtrasOnPitch) < 20.f) return Fail(TEXT("toggle pitch did not change"));
					const TCHAR* Labels[] = {TEXT("CABIN_Light_0"), TEXT("CABIN_Light_1"), TEXT("CABIN_Light_2"), TEXT("CABIN_Light_Bedroom"), TEXT("CABIN_Light_Study")};
					for (const TCHAR* Label : Labels)
						if (LightIntensity(Label) > 0.01f) return Fail(TEXT("interior light not zero"));
					if (!PromptHas(TEXT("开灯"))) return Fail(TEXT("interior prompt not reopen"));
					UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA lightfade stage=1 midFactor=%.3f startPitch=%.1f midPitch=%.1f endPitch=%.1f"),
						ExtrasMidFactor, ExtrasOnPitch, ExtrasMidPitch, ExtrasOffPitch);
					return Advance(true);
				}
				return true;
			}
			if (ProbeStage == 2)
			{
				auto* SwInt = FindSwitch(TEXT("Switch_Interior"));
				if (!SwInt) return Fail(TEXT("interior switch missing"));
				AimAt(SwInt->GetActorLocation());
				const float* Init0 = ExtrasInit.Find(TEXT("CABIN_Light_0"));
				if (!Init0 || *Init0 <= 0.f) return Fail(TEXT("interior init missing"));
				if (ExtrasSeg == 3)
				{
					// Retry loop-back to off after a frame gap skipped the sample window.
					if (!bExtrasActed && Focused() == SwInt) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
					if (bExtrasActed && Age - ExtrasActAt > 0.4f)
					{
						if (SwInt->IsLightOn() || SwInt->IsTransitioning()) return Fail(TEXT("interior retry back-off failed"));
						ExtrasSeg = ExtrasRetrySeg; bExtrasActed = false; ExtrasActAt = 0.f;
					}
					return true;
				}
				if (ExtrasSeg == 0)
				{
					if (!bExtrasActed && Focused() == SwInt) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
					if (bExtrasActed && !bExtrasReversed)
					{
						const float FactorNow = LightIntensity(TEXT("CABIN_Light_0")) / (*Init0);
						if (FactorNow > 0.2f && FactorNow < 0.8f)
						{
							ExtrasReverseFactor = FactorNow; ExtrasReversePitch = SwInt->GetTogglePitchDegrees();
							TapE(); bExtrasReversed = true; ++ExtrasSeg; ExtrasActAt = Age;
							UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA lightreverse stage=2 reverseFactor=%.3f reversePitch=%.1f startPitch=%.1f targetPitch=%.1f"),
								ExtrasReverseFactor, ExtrasReversePitch, ExtrasOnPitch, ExtrasOffPitch);
						}
					}
					if (bExtrasActed && !bExtrasReversed && Age - ExtrasActAt > 0.4f)
					{
						if (ExtrasFadeAttempts == 0) { ExtrasFadeAttempts = 1; ExtrasRetrySeg = 0; ExtrasSeg = 3; bExtrasActed = false; ExtrasActAt = 0.f; return true; }
						return Fail(TEXT("interior fade-in mid sample missing after retry"));
					}
					return true;
				}
				if (ExtrasSeg == 1)
				{
					if (Age - ExtrasActAt > 0.4f)
					{
						if (SwInt->IsLightOn()) return Fail(TEXT("reverse did not turn off"));
						if (SwInt->IsTransitioning()) return Fail(TEXT("reverse still transitioning"));
						if (FMath::Abs(SwInt->GetCurrentIntensityFactor()) > 0.001f) return Fail(TEXT("reverse factor residual"));
						if (LightIntensity(TEXT("CABIN_Light_0")) > 0.01f) return Fail(TEXT("reverse light residual"));
						if (FMath::Abs(SwInt->GetTogglePitchDegrees() - ExtrasOffPitch) > 0.5f) return Fail(TEXT("reverse pitch not at off"));
						++ExtrasSeg; bExtrasActed = false; ExtrasActAt = 0.f;
					}
					return true;
				}
				if (!bExtrasActed && Focused() == SwInt) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && !bExtrasRecoverySampled)
				{
					const float FactorNow = LightIntensity(TEXT("CABIN_Light_0")) / (*Init0);
					if (FactorNow > 0.05f && FactorNow < 0.95f)
					{
						bExtrasRecoverySampled = true; ExtrasMidFactor = FactorNow; ExtrasMidPitch = SwInt->GetTogglePitchDegrees();
					}
				}
				if (bExtrasActed && Age - ExtrasActAt > 0.4f)
				{
					if (!bExtrasRecoverySampled)
					{
						if (ExtrasFadeAttempts == 0) { ExtrasFadeAttempts = 1; ExtrasRetrySeg = 2; ExtrasSeg = 3; bExtrasActed = false; ExtrasActAt = 0.f; return true; }
						return Fail(TEXT("interior recovery mid sample missing after retry"));
					}
					if (!SwInt->IsLightOn()) return Fail(TEXT("interior switch stayed off"));
					if (SwInt->IsTransitioning()) return Fail(TEXT("interior still transitioning after restore"));
					if (FMath::Abs(SwInt->GetCurrentIntensityFactor() - 1.f) > 0.001f) return Fail(TEXT("factor not restored to one"));
					if (FMath::Abs(SwInt->GetTogglePitchDegrees() - ExtrasOnPitch) > 0.5f) return Fail(TEXT("pitch not restored to on"));
					if (!InteriorLabelsRestored()) return Fail(TEXT("interior intensities not restored"));
					UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA lightfade stage=2 reverseFactor=%.3f recoveryFactor=%.3f startPitch=%.1f midPitch=%.1f endPitch=%.1f"),
						ExtrasReverseFactor, ExtrasMidFactor, ExtrasOffPitch, ExtrasMidPitch, ExtrasOnPitch);
					return Advance(true);
				}
				return true;
			}
			if (ProbeStage == 3)
			{
				if (ProbeFrame > 1) return true;
				if (!StandTeleport(-514.f, -188.f)) return Fail(TEXT("porch switch station blocked"));
				return Advance(false);
			}
			if (ProbeStage == 4)
			{
				auto* SwPorch = FindSwitch(TEXT("Switch_Porch"));
				if (!SwPorch) return Fail(TEXT("porch switch missing"));
				AimAt(SwPorch->GetActorLocation());
				if (ExtrasSeg == 2)
				{
					if (!bExtrasActed && Focused() == SwPorch) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
					if (bExtrasActed && Age - ExtrasActAt > 0.4f)
					{
						if (!SwPorch->IsLightOn() || SwPorch->IsTransitioning()) return Fail(TEXT("porch retry back-on failed"));
						ExtrasSeg = 0; bExtrasActed = false; ExtrasActAt = 0.f;
					}
					return true;
				}
				if (!bExtrasActed && Focused() == SwPorch) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && !bExtrasMidSampled)
				{
					const float* InitP = ExtrasInit.Find(TEXT("PorchLight"));
					const float IP = LightIntensity(TEXT("PorchLight"));
					if (InitP && *InitP > 0.f && IP > 0.01f)
					{
						const float FactorNow = IP / (*InitP);
						if (FactorNow > 0.05f && FactorNow < 0.95f)
						{
							bExtrasMidSampled = true; ExtrasMidFactor = FactorNow; ExtrasMidPitch = SwPorch->GetTogglePitchDegrees();
						}
					}
				}
				if (bExtrasActed && Age - ExtrasActAt > 0.4f)
				{
					if (!bExtrasMidSampled)
					{
						if (ExtrasFadeAttempts == 0) { ExtrasFadeAttempts = 1; ExtrasSeg = 2; bExtrasActed = false; ExtrasActAt = 0.f; return true; }
						return Fail(TEXT("porch fade mid sample missing after retry"));
					}
					if (SwPorch->IsLightOn()) return Fail(TEXT("porch switch stayed on"));
					if (SwPorch->IsTransitioning()) return Fail(TEXT("porch still transitioning"));
					if (FMath::Abs(SwPorch->GetCurrentIntensityFactor()) > 0.001f) return Fail(TEXT("porch factor residual"));
					const float PorchOffPitch = SwPorch->GetTogglePitchDegrees();
					if (FMath::Abs(PorchOffPitch - ExtrasPorchOnPitch) < 20.f) return Fail(TEXT("porch toggle pitch did not change"));
					if (LightIntensity(TEXT("PorchLight")) > 0.01f) return Fail(TEXT("porch light not zero"));
					if (!PromptHas(TEXT("开灯"))) return Fail(TEXT("porch prompt not reopen"));
					// Frame the porch shot between the switch and the sconce above it on the same pillar.
					bool bFoundSconce = false;
					for (TActorIterator<AActor> It(World); It; ++It)
					{
						if (MatchesActorLabelOrName(*It, TEXT("Lodge_Sconce_-190")))
						{
							AimAt((SwPorch->GetActorLocation() + It->GetActorLocation()) * 0.5f);
							bFoundSconce = true;
							break;
						}
					}
					if (!bFoundSconce) UE_LOG(LogLakeside, Warning, TEXT("HomeExtrasQA stage=4 sconce Lodge_Sconce_-190 not found, shot keeps switch framing"));
					UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA lightfade stage=4 midFactor=%.3f startPitch=%.1f midPitch=%.1f endPitch=%.1f"),
						ExtrasMidFactor, ExtrasPorchOnPitch, ExtrasMidPitch, PorchOffPitch);
					return Advance(true);
				}
				return true;
			}
			if (ProbeStage == 5)
			{
				auto* SwPorch = FindSwitch(TEXT("Switch_Porch"));
				if (!SwPorch) return Fail(TEXT("porch switch missing"));
				AimAt(SwPorch->GetActorLocation());
				if (!bExtrasActed && Focused() == SwPorch) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && Age - ExtrasActAt > 0.4f)
				{
					if (!SwPorch->IsLightOn()) return Fail(TEXT("porch switch stayed off"));
					const float* Init = ExtrasInit.Find(TEXT("PorchLight"));
					if (!Init || FMath::Abs(LightIntensity(TEXT("PorchLight")) - *Init) > 1.f) return Fail(TEXT("porch intensity not restored"));
					return Advance(false);
				}
				return true;
			}
			if (ProbeStage == 6)
			{
				auto* Seat = FindSeat();
				if (!Seat) return Fail(TEXT("seat missing"));
				if (ProbeFrame == 1 && !StandTeleport(-500.f, -340.f)) return Fail(TEXT("seat station blocked"));
				if (!bExtrasActed) AimAt(FVector(-560, -340, 55));
				if (!bExtrasActed && Focused() == Seat) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && Age - ExtrasActAt > 0.6f)
				{
					if (Pawn->GetCurrentSeat() != Seat) return Fail(TEXT("not seated"));
					if (FVector::Dist(CamLoc(), Seat->GetSitCameraTransform().GetLocation()) > 30.f) return Fail(TEXT("camera not at sit eye"));
					if (Pawn->GetCharacterMovement()->MovementMode != MOVE_None) return Fail(TEXT("movement not disabled while seated"));
					if (!PromptHas(TEXT("起身"))) return Fail(TEXT("stand prompt missing"));
					return Advance(true);
				}
				return true;
			}
			if (ProbeStage == 7)
			{
				auto* Seat = FindSeat();
				if (!Seat) return Fail(TEXT("seat missing"));
				if (!bExtrasActed && Age - ExtrasAt > 0.4f) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && Age - ExtrasActAt > 1.6f)
				{
					if (Pawn->GetCurrentSeat() != nullptr) return Fail(TEXT("still seated after E"));
					UCharacterMovementComponent* Move = Pawn->GetCharacterMovement();
					if (!Move || Move->MovementMode != MOVE_Walking || !Move->IsMovingOnGround()) return Fail(TEXT("not walking on ground after stand"));
					if (FVector::Dist2D(Pawn->GetActorLocation(), Seat->GetStandLocation()) > 90.f) return Fail(TEXT("stand location far from anchor"));
					const float Z = Pawn->GetActorLocation().Z;
					if (Z < 85.f || Z > 165.f) return Fail(TEXT("stand height off terrace"));
					return Advance(false);
				}
				return true;
			}
			if (ProbeStage == 8)
			{
				auto* DoorBack = FindDoorBack();
				if (!DoorBack) return Fail(TEXT("back door missing"));
				if (ProbeFrame == 1 && !StandTeleport(320.f, 465.f)) return Fail(TEXT("back door station blocked"));
				AimAt(FVector(410, 495, 115));
				if (!bExtrasActed && Focused() == DoorBack) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && Age - ExtrasActAt > 1.0f)
				{
					if (!DoorBack->IsOpen()) return Fail(TEXT("back door did not open"));
					if (DoorBack->GetDoorMesh())
					{
						const float MeshYaw = DoorBack->GetDoorMesh()->GetComponentRotation().Yaw;
						if (FMath::Abs(FMath::Abs(MeshYaw) - 90.f) > 20.f) return Fail(TEXT("back door panel did not swing open"));
						UE_LOG(LogLakeside, Display, TEXT("HomeExtrasQA doorback open mesh=%s yaw=%.1f"),
							*DoorBack->GetDoorMesh()->GetComponentLocation().ToString(), MeshYaw);
					}
					return Advance(false);
				}
				return true;
			}
			auto SteerSeg = [&](const FVector& Target, float Tol) -> int32 {
				const FVector Here = Pawn->GetActorLocation();
				const float D = FVector::Dist2D(Here, Target);
				if (D < Tol) return 1;
				if (D < ExtrasBestDist - 12.f) { ExtrasBestDist = D; ExtrasProgressAt = Age; }
				if (Age - ExtrasProgressAt > 4.f) return -1;
				const FVector Dir = FVector(Target.X - Here.X, Target.Y - Here.Y, 0.f).GetSafeNormal();
				PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
				Pawn->AddMovementInput(Dir, 1.f);
				return 0;
			};
			if (ProbeStage == 9)
			{
				ExtrasMaxX = FMath::Max(ExtrasMaxX, Pawn->GetActorLocation().X);
				const FVector Segs[2] = {FVector(375, 495, 0), FVector(560, 495, 0)};
				const int32 R = SteerSeg(Segs[ExtrasSeg], ExtrasSeg == 0 ? 45.f : 50.f);
				if (R < 0) { UE_LOG(LogLakeside, Error, TEXT("HomeExtrasQA steer out stuck seg=%d loc=%s"), ExtrasSeg, *Pawn->GetActorLocation().ToString()); return Fail(TEXT("walk out stuck")); }
				if (R == 1)
				{
					if (ExtrasSeg == 0) { ++ExtrasSeg; ExtrasBestDist = 1e20f; ExtrasProgressAt = Age; return true; }
					if (ExtrasMaxX < 450.f) return Fail(TEXT("pawn never exited doorway"));
					PC->SetControlRotation(FRotator(0.f, 180.f, 0.f));
					return Advance(true);
				}
				return true;
			}
			if (ProbeStage == 10)
			{
				ExtrasMinX = FMath::Min(ExtrasMinX, Pawn->GetActorLocation().X);
				const FVector Segs[2] = {FVector(375, 495, 0), FVector(320, 465, 0)};
				const int32 R = SteerSeg(Segs[ExtrasSeg], ExtrasSeg == 0 ? 45.f : 50.f);
				if (R < 0) { UE_LOG(LogLakeside, Error, TEXT("HomeExtrasQA steer in stuck seg=%d loc=%s"), ExtrasSeg, *Pawn->GetActorLocation().ToString()); return Fail(TEXT("walk in stuck")); }
				if (R == 1)
				{
					if (ExtrasSeg == 0) { ++ExtrasSeg; ExtrasBestDist = 1e20f; ExtrasProgressAt = Age; return true; }
					if (ExtrasMinX > 380.f) return Fail(TEXT("pawn never re-entered"));
					return Advance(false);
				}
				return true;
			}
			if (ProbeStage == 11)
			{
				auto* DoorBack = FindDoorBack();
				if (!DoorBack || !DoorBack->GetDoorMesh()) return Fail(TEXT("back door missing"));
				AimAt(DoorBack->GetDoorMesh()->GetComponentLocation() + FVector(0, 0, 45));
				if (!bExtrasActed && Focused() == DoorBack) { TapE(); bExtrasActed = true; ExtrasActAt = Age; }
				if (bExtrasActed && Age - ExtrasActAt > 1.2f)
				{
					if (DoorBack->IsOpen()) return Fail(TEXT("back door did not close"));
					if (!DoorBack->GetDoorMesh() || DoorBack->GetDoorMesh()->GetCollisionEnabled() != ECollisionEnabled::QueryAndPhysics)
						return Fail(TEXT("closed door collision not restored"));
					if (FMath::Abs(DoorBack->GetDoorMesh()->GetComponentRotation().Yaw) > 20.f)
						return Fail(TEXT("back door panel did not swing shut"));
					return Advance(true);
				}
				return true;
			}
			return Fail(TEXT("invalid stage"));
		}

		bool bHomeFlowShot = false;
		bool bHomeResume = false;
		bool bPaintPersistShot = false;
		bool bPaintFeelShot = false;
		bool bPaintResume = false;
		int32 PaintExpectedHome = -1;
		int32 PaintSubStep = 0;
		int32 PaintSubStepFrame = 0;
		bool bHomeFinish = false;
		bool bFinishThrowObserved = false;
		bool bHomeWalkShot = false;
		FVector HomeWalkStand = FVector::ZeroVector;
		bool bHomeWalkStandReady = false;
		bool bHomeWalkDown = false;
		bool bHomeWalkPressed = false;
		bool bHomeWalkStageShot = false;
		bool bHomeWalkDoorShot = false;
		float HomeWalkDoorAt = -1.f;
		float HomeWalkActAt = 0.f;
		int32 HomeWalkStrip = 0;
		int32 HomeWalkWp = 0;
		float HomeWalkBest = 1e20f;
		float HomeWalkTravelCm = 0.f;
		FVector HomeWalkPrevLoc = FVector::ZeroVector;
		bool bHomeWalkPrevSet = false;
		FVector HomeWalkCarryFrom = FVector::ZeroVector;
		bool TickHomeFinish(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto Fail = [&](const TCHAR* Why) {
				UE_LOG(LogLakeside,Error,TEXT("HomeFinishQA failed stage=%d why=%s loc=%s prompt=%s"),ProbeStage,Why,
					*Pawn->GetActorLocation().ToString(),*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
				FPlatformMisc::RequestExit(false,TEXT("HomeFinishQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission) return Fail(TEXT("missing subsystems"));
			auto Key = [PC](FKey K,EInputEvent E) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0),K,E,FPlatformTime::Cycles64()));
			};
			auto Tap = [&](FKey K) { Held=K; Key(K,IE_Pressed); };
			auto Face = [&](FVector P) { PC->SetControlRotation((P-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation()); };
			ALakesideTrashActor* Trash=nullptr;
			ALakesideTrashBinActor* Bin=nullptr;
			ALakesideDirtActor* Dirt=nullptr;
			ALakesideRepairSpotActor* Repair=nullptr;
			const FName TrashTag=ProbeStage<=2 ? TEXT("M2_Trash_Box2") : TEXT("M2_Trash_Bag");
			for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) if (It->ActorHasTag(TrashTag)) Trash=*It;
			for (TActorIterator<ALakesideTrashBinActor> It(World); It; ++It) Bin=*It;
			const FName DirtTags[4]={TEXT("M2_Dirt_Entry"),TEXT("M2_Dirt_Living"),TEXT("M2_Dirt_Dining"),TEXT("M2_Dirt_Porch")};
			if (ProbeStage>=5 && ProbeStage<=8)
				for (TActorIterator<ALakesideDirtActor> It(World); It; ++It) if (It->ActorHasTag(DirtTags[ProbeStage-5])) Dirt=*It;
			if (ProbeStage==9 || ProbeStage==10)
				for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
					if (It->ActorHasTag(ProbeStage==9 ? TEXT("M2_Repair_Deck") : TEXT("M2_Repair_Entry"))) Repair=*It;
			if (!Trash || !Bin || (ProbeStage>=5 && ProbeStage<=8 && !Dirt) || ((ProbeStage==9 || ProbeStage==10) && !Repair)) return Fail(TEXT("missing target"));
			if (ProbeFrame++==0)
			{
				RenoStageAt=Age; RepairClickAt=Age;
				if (ProbeStage==3) { FlowSub=0; bFinishThrowObserved=false; }
				if (bHomeResume && ProbeStage==0) { ProbeStage=11; }
				if (ProbeStage==1 || ProbeStage==3)
				{
					Pawn->SetActorLocation(ProbeStage==1 ? FVector(-180,-160,124) : FVector(-295,26,124),false,nullptr,ETeleportType::TeleportPhysics);
					Face(Trash->GetComponentsBoundingBox(true).GetCenter());
				}
				if (ProbeStage==2 || ProbeStage==4)
				{
					Pawn->SetActorLocation(FVector(-215,95,124),false,nullptr,ETeleportType::TeleportPhysics); Face(Bin->GetDropTargetLocation());
				}
				if (Dirt || Repair)
				{
					const FVector Target=Dirt ? Dirt->GetActorLocation() : Repair->GetActorLocation();
					const FVector Aim=Target+FVector(0,0,5);
					const FVector EyeOffset=Pawn->GetFirstPersonCamera()->GetComponentLocation()-Pawn->GetActorLocation();
					bool bFound=false;
					for (float Radius : {80.f,120.f,160.f})
					{
						for (int32 Angle=0; Angle<16; ++Angle)
						{
							const float A=Angle*PI/8.f;
							const FVector XY=Target+FVector(FMath::Cos(A)*Radius,FMath::Sin(A)*Radius,0);
							float GroundZ=0.f;
							if (!FlowGroundAt(World,Pawn,XY.X,XY.Y,0,GroundZ) || !FlowCapsuleFree(World,Pawn,XY.X,XY.Y,GroundZ)) continue;
							const FVector Stand(XY.X,XY.Y,GroundZ+88.f);
							FHitResult Hit; FCollisionQueryParams Q(SCENE_QUERY_STAT(HomeFinishStand),false,Pawn);
							World->LineTraceSingleByChannel(Hit,Stand+EyeOffset,Aim,ECC_Visibility,Q);
							if (Hit.GetActor()!=(Dirt ? static_cast<AActor*>(Dirt) : static_cast<AActor*>(Repair))) continue;
							Pawn->SetActorLocation(Stand,false,nullptr,ETeleportType::TeleportPhysics); bFound=true; break;
						}
						if (bFound) break;
					}
					if (!bFound) return Fail(TEXT("no clear standing spot with target visibility"));
					Face(Aim);
				}
				if (ProbeStage==14)
				{
					Pawn->SetActorLocation(FVector(205,-55,124),false,nullptr,ETeleportType::TeleportPhysics); Face(FVector(342,42,110));
				}
			}
			if (ProbeStage==3 && ProbeFrame==11)
			{
				Face(Trash->GetComponentsBoundingBox(true).GetCenter());
				FHitResult Hit; FCollisionQueryParams Params(SCENE_QUERY_STAT(HomeFinishBag),false,Pawn);
				const FVector Eye=Pawn->GetFirstPersonCamera()->GetComponentLocation();
				World->LineTraceSingleByChannel(Hit,Eye,Trash->GetComponentsBoundingBox(true).GetCenter(),ECC_Visibility,Params);
				UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag target=%s bounds=%s hit=%s at=%s"),*Trash->GetActorLocation().ToString(),
					*Trash->GetComponentsBoundingBox(true).ToString(),*GetNameSafe(Hit.GetActor()),*Hit.Location.ToString());
				auto* Mesh=Trash->FindComponentByClass<UStaticMeshComponent>();
				auto* Body=Mesh ? Mesh->GetBodySetup() : nullptr;
				UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag collision actor=%d enabled=%d visibility=%d simple=%d trace=%d"),Trash->GetActorEnableCollision(),
					Mesh ? (int32)Mesh->GetCollisionEnabled() : -1,Mesh ? (int32)Mesh->GetCollisionResponseToChannel(ECC_Visibility) : -1,
					Body ? Body->AggGeom.GetElementCount() : -1,Body ? (int32)Body->CollisionTraceFlag : -1);
				FScreenshotRequest::RequestScreenshot(FString(TEXT("finish_bag_aim")),true,false);
			}
			if (ProbeFrame==12)
			{
				if (ProbeStage>=1 && ProbeStage<=4) Tap(EKeys::E);
				if (Dirt) Tap(EKeys::Two);
				if (Repair) Tap(EKeys::Three);
				if (ProbeStage==12) Tap(EKeys::M);
				if (ProbeStage==13 || ProbeStage==18) Tap(EKeys::Escape);
				if (ProbeStage==14) Tap(EKeys::F);
				if (ProbeStage==15) Tap(EKeys::Enter);
				if (ProbeStage==16 || ProbeStage==17) Tap(EKeys::Tab);
			}
			if (ProbeFrame==25 && Dirt) Key(EKeys::LeftMouseButton,IE_Pressed);
			if (ProbeFrame==25 && ProbeStage==12) Tap(EKeys::Tab);
			if (Repair && ProbeFrame>25 && Age-RepairClickAt>=.35f)
			{
				Key(EKeys::LeftMouseButton,IE_Pressed); Key(EKeys::LeftMouseButton,IE_Released); RepairClickAt=Age;
			}
			if (Age-RenoStageAt>(ProbeStage==3 ? 14.f : 6.f)) return Fail(TEXT("operation timeout"));
			if (Age-RenoStageAt<1.5f || ProbeFrame<35) return true;
			if (ProbeStage==3)
			{
				auto* Mesh=Trash->FindComponentByClass<UStaticMeshComponent>();
				if (!Mesh) return Fail(TEXT("bag mesh"));
				if (FlowSub==0)
				{
					if (Pawn->GetHeldTrash()!=Trash) return Fail(TEXT("bag pickup"));
					PC->SetControlRotation(FRotator(-15,0,0)); Tap(EKeys::LeftMouseButton); FlowSub=1; FlowSubAt=Age; return true;
				}
				if (FlowSub==1)
				{
					if (!bFinishThrowObserved && Age-FlowSubAt>=.1f)
					{
						if (Pawn->GetHeldTrash() || Trash->IsHeld() || !Mesh->IsSimulatingPhysics()) return Fail(TEXT("bag throw did not launch"));
						bFinishThrowObserved=true;
						UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag throw launched speed=%.2f"),Mesh->GetPhysicsLinearVelocity().Size());
					}
					if (Age-FlowSubAt<3.7f) return true;
					if (Pawn->GetHeldTrash()!=Trash || !Trash->IsHeld() || Mesh->IsSimulatingPhysics()) return Fail(TEXT("bag missed throw recovery"));
					UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag missed throw returned"));
					Pawn->SetActorLocation(FVector(-180,-160,124),false,nullptr,ETeleportType::TeleportPhysics);
					PC->SetControlRotation(FRotator(-45,180,0)); FlowSub=2; FlowSubAt=Age; return true;
				}
				if (FlowSub==2)
				{
					if (Age-FlowSubAt<.4f) return true;
					Tap(EKeys::E); FlowSub=3; FlowSubAt=Age; return true;
				}
				if (FlowSub==3)
				{
					if (Age-FlowSubAt<2.f) return true;
					UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag drop held=%d cleared=%d minZ=%.2f speed=%.2f loc=%s"),Trash->IsHeld(),Trash->IsCleared(),
						Trash->GetComponentsBoundingBox(true).Min.Z,Mesh->GetPhysicsLinearVelocity().Size(),*Trash->GetActorLocation().ToString());
					if (Pawn->GetHeldTrash() || Trash->IsHeld() || Trash->IsCleared() || Mesh->GetPhysicsLinearVelocity().Size()>22.f ||
					!FMath::IsNearlyEqual(Trash->GetComponentsBoundingBox(true).Min.Z,36.f,8.f)) return Fail(TEXT("bag manual drop floor"));
					UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA bag manual drop stable minZ=%.2f speed=%.2f"),Trash->GetComponentsBoundingBox(true).Min.Z,Mesh->GetPhysicsLinearVelocity().Size());
					Face(Trash->GetComponentsBoundingBox(true).GetCenter()); FlowSub=4; FlowSubAt=Age; return true;
				}
				if (FlowSub==4)
				{
					if (Age-FlowSubAt<.2f) return true;
					Tap(EKeys::E); FlowSub=5; FlowSubAt=Age; return true;
				}
				if (Age-FlowSubAt<.5f) return true;
			}
			if (Dirt && !Dirt->IsCleaned()) return true;
			if (Repair && !Repair->IsRepaired()) return true;
			if (Dirt) Key(EKeys::LeftMouseButton,IE_Released);
			const int32 Expected=ProbeStage<2 ? 8 : ProbeStage<4 ? 7 : ProbeStage<5 ? 6 : ProbeStage<=10 ? 10-ProbeStage : 0;
			if (!Save->HasLoadedSave() || Save->GetBalance()!=1120 || Save->GetLastBasePayout()!=1200 || Save->GetLastBonusPayout()!=0 ||
				Save->GetToolLevel()!=2 || !Save->IsBeaconLit() || Commission->GetState()!=ELakesideCommissionState::Delivered ||
				Reno->GetHomeRemainingCount()!=Expected || Reno->GetShedRemainingCount()!=0 || Save->GetCompletedTargets().Num()!=13-Expected)
				return Fail(TEXT("progress or payout mismatch"));
			if ((ProbeStage==1 || ProbeStage==3) && Pawn->GetHeldTrash()!=Trash) return Fail(TEXT("pickup"));
			if ((ProbeStage==2 || ProbeStage==4) && (!Trash->IsCleared() || Pawn->GetHeldTrash())) return Fail(TEXT("deposit"));
			if (ProbeStage>=11)
			{
				if (HUD->GetCommissionNextAction()!=TEXT("工钱已到账，去书房电脑挑选家具")) return Fail(TEXT("completed next action"));
				if (ProbeStage==11 && (!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("去书房电脑挑选家具")) ||
					WidgetTreeHasText(HUD->GetRootWidget(),TEXT("对准餐桌旁的废料筐按 E 放入")))) return Fail(TEXT("tracker guidance"));
				if (ProbeStage==12 && (!HUD->IsDeviceOpen() || HUD->GetPhoneTabIndex()!=1 || HUD->IsShowingShedList())) return Fail(TEXT("phone list"));
				if (ProbeStage==12 && (!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("已完成 11 件，还剩 0 件")) ||
					!WidgetTreeHasText(HUD->GetRootWidget(),HUD->GetCommissionNextAction()))) return Fail(TEXT("phone rendered completion"));
				if (ProbeStage>=14 && ProbeStage<=17 && (!HUD->IsDesktopOpen() || HUD->GetOsPageIndex()!=(ProbeStage<=15 ? 0 : ProbeStage-15))) return Fail(TEXT("computer page"));
				if (ProbeStage==15 && (!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("本次到账 ¥1200")) ||
					!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("交房时小屋还有家务未完成，本次没有讲究奖金\n拖把和修补锤已升到二级，擦洗和敲钉更快了\n回家看看湖对面，棚屋的灯已经亮了")))) return Fail(TEXT("mail historical payout"));
				if (ProbeStage==16 && (!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("已全部完成")) ||
					!WidgetTreeHasText(HUD->GetRootWidget(),TEXT("工钱已到账，去家居商城挑选家具")))) return Fail(TEXT("computer rendered completion"));
				if ((ProbeStage==13 || ProbeStage==18) && (HUD->IsDeviceOpen() || PC->bShowMouseCursor || PC->IsMoveInputIgnored() || PC->IsLookInputIgnored())) return Fail(TEXT("device close"));
			}
			if (!bRequestedShot && (ProbeStage==4 || ProbeStage==8 || ProbeStage==11 || ProbeStage==12 || ProbeStage==15 || ProbeStage==16 || ProbeStage==17))
			{
				FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("finish_%s%02d"),bHomeResume ? TEXT("restart_") : TEXT(""),ProbeStage),true,false); bRequestedShot=true; return true;
			}
			if (FScreenshotRequest::IsScreenshotRequested()) return true;
			UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA stage=%d home=%d completed=%d balance=%d bonus=%d resume=%d"),ProbeStage,Expected,Save->GetCompletedTargets().Num(),Save->GetBalance(),Save->GetLastBonusPayout(),bHomeResume);
			if (ProbeStage==18)
			{
				UE_LOG(LogLakeside,Display,TEXT("HomeFinishQA complete resume=%d home=0 balance=1120 bonus=0"),bHomeResume);
				FPlatformMisc::RequestExit(false,TEXT("HomeFinishQA.Done")); return false;
			}
			++ProbeStage; ProbeFrame=0; bRequestedShot=false; return true;
		}
		// Continuous on-foot home errands: one process walks every leg between
		// stations with the collision A* walker (no teleports after load).
		bool TickHomeWalkShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			ALakesideTrashActor* Box1 = nullptr;
			ALakesideTrashActor* Box2 = nullptr;
			ALakesideTrashActor* Bag = nullptr;
			ALakesideTrashBinActor* Bin = nullptr;
			ALakesideDirtActor* DirtEntry = nullptr;
			ALakesideDirtActor* DirtLiving = nullptr;
			ALakesideDirtActor* DirtDining = nullptr;
			ALakesideDirtActor* DirtPorch = nullptr;
			ALakesideRepairSpotActor* RepairDeck = nullptr;
			ALakesideRepairSpotActor* RepairEntry = nullptr;
			ALakesidePaintWallActor* Wall = nullptr;
			ALakesideCarryItemActor* Carry = nullptr;
			ALakesideInstallSlotActor* Slot = nullptr;
			for (TActorIterator<ALakesideTrashActor> It(World); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_Trash_Box1"))) Box1 = *It;
				else if (It->ActorHasTag(TEXT("M2_Trash_Box2"))) Box2 = *It;
				else if (It->ActorHasTag(TEXT("M2_Trash_Bag"))) Bag = *It;
			}
			for (TActorIterator<ALakesideTrashBinActor> It(World); It; ++It) Bin = *It;
			for (TActorIterator<ALakesideDirtActor> It(World); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_Dirt_Entry"))) DirtEntry = *It;
				else if (It->ActorHasTag(TEXT("M2_Dirt_Living"))) DirtLiving = *It;
				else if (It->ActorHasTag(TEXT("M2_Dirt_Dining"))) DirtDining = *It;
				else if (It->ActorHasTag(TEXT("M2_Dirt_Porch"))) DirtPorch = *It;
			}
			for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_Repair_Deck"))) RepairDeck = *It;
				else if (It->ActorHasTag(TEXT("M2_Repair_Entry"))) RepairEntry = *It;
			}
			for (TActorIterator<ALakesidePaintWallActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			for (TActorIterator<ALakesideCarryItemActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_Carry_Firewood"))) Carry = *It;
			for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It)
				if (It->ActorHasTag(TEXT("M2_CarrySlot_Firewood"))) Slot = *It;
			auto Fail = [&](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("HomeWalkQA failed stage=%d sub=%d why=%s loc=%s prompt=%s"), ProbeStage, FlowSub, Why,
					*Pawn->GetActorLocation().ToString(), *Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), EKeys::LeftMouseButton, IE_Released, FPlatformTime::Cycles64()));
				FPlatformMisc::RequestExit(false, TEXT("HomeWalkQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Box1 || !Box2 || !Bag || !Bin || !DirtEntry || !DirtLiving ||
				!DirtDining || !DirtPorch || !RepairDeck || !RepairEntry || !Wall || !Carry || !Slot)
				return Fail(TEXT("missing actors"));
			if (Age > 900.f) return Fail(TEXT("overall timeout"));
			const FVector Loc = Pawn->GetActorLocation();
			if (bHomeWalkPrevSet && !bHomeResume)
			{
				const float StepCm = FVector::Dist2D(Loc, HomeWalkPrevLoc);
				if (StepCm < 200.f) HomeWalkTravelCm += StepCm;
			}
			HomeWalkPrevLoc = Loc; bHomeWalkPrevSet = true;
			if (ProbeFrame++ == 0) { RenoStageAt = Age; FlowSubAt = Age; HomeWalkActAt = Age; }
			auto Key = [PC](FKey K, EInputEvent E) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, E, FPlatformTime::Cycles64()));
			};
			auto Tap = [&](FKey K) { Held = K; Key(K, IE_Pressed); };
			auto Face = [&](const FVector& P) { PC->SetControlRotation((P - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation()); };
			const FBox Indoor(FVector(-400, -650, 0), FVector(400, 650, 400));
			const FBox PorchExt(FVector(-780, -650, 0), FVector(400, 650, 400));
			auto CheckFixture = [&](int32 ExpectedHome) -> bool {
				return Save->HasLoadedSave() && Save->GetBalance() == 1120 && Save->GetLastBasePayout() == 1200 &&
					Save->GetLastBonusPayout() == 0 && Save->GetToolLevel() == 2 && Save->IsBeaconLit() &&
					Commission->GetState() == ELakesideCommissionState::Delivered && Reno->GetShedRemainingCount() == 0 &&
					Reno->GetHomeRemainingCount() == ExpectedHome && Save->GetCompletedTargets().Num() == 13 - ExpectedHome;
			};
			auto NextStage = [&]() {
				if (bHomeWalkPressed) { Key(EKeys::LeftMouseButton, IE_Released); bHomeWalkPressed = false; }
				UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA stage=%d home=%d loc=%s travel=%.0f"), ProbeStage,
					Reno->GetHomeRemainingCount(), *Pawn->GetActorLocation().ToString(), HomeWalkTravelCm);
				++ProbeStage; ProbeFrame = 0; FlowSub = 0;
				bFlowWalkInit = false; WalkPts.Reset();
				bHomeWalkStandReady = false; bHomeWalkDown = false; bHomeWalkPressed = false; bHomeWalkStageShot = false; bHomeWalkDoorShot = false; HomeWalkDoorAt = -1.f;
				bRequestedShot = false; HomeWalkStrip = 0; HomeWalkWp = 0; HomeWalkBest = 1e20f;
			};
			auto ShotReady = [&](const TCHAR* Name) -> bool {
				if (!bRequestedShot)
				{
					FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
					bRequestedShot = true;
					return false;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return false;
				bRequestedShot = false;
				return true;
			};
			auto FindStand = [&](AActor* Target, const FVector& Aim) -> bool {
				const FVector T = Target->GetActorLocation();
				const FVector EyeOffset = Pawn->GetFirstPersonCamera()->GetComponentLocation() - Pawn->GetActorLocation();
				for (float Radius : { 90.f, 120.f, 150.f, 185.f, 215.f, 245.f })
					for (int32 Angle = 0; Angle < 16; ++Angle)
					{
						const float A = Angle * PI / 8.f;
						const FVector XY = T + FVector(FMath::Cos(A) * Radius, FMath::Sin(A) * Radius, 0);
						float GroundZ = 0.f;
						if (!FlowGroundAt(World, Pawn, XY.X, XY.Y, 0, GroundZ) || !FlowCapsuleFree(World, Pawn, XY.X, XY.Y, GroundZ)) continue;
						const FVector Stand(XY.X, XY.Y, GroundZ);
						FHitResult Hit; FCollisionQueryParams Q(SCENE_QUERY_STAT(HomeWalkStand), false, Pawn);
						World->LineTraceSingleByChannel(Hit, Stand + EyeOffset + FVector(0, 0, 88.f), Aim, ECC_Visibility, Q);
						if (Hit.GetActor() != Target) continue;
						HomeWalkStand = Stand;
						return true;
					}
				return false;
			};
			auto FindStandAt = [&](AActor* Target, const FVector& Aim, const FVector& XY) -> bool {
				const FVector EyeOffset = Pawn->GetFirstPersonCamera()->GetComponentLocation() - Pawn->GetActorLocation();
				float GroundZ = 0.f;
				if (!FlowGroundAt(World, Pawn, XY.X, XY.Y, 0, GroundZ) || !FlowCapsuleFree(World, Pawn, XY.X, XY.Y, GroundZ)) return false;
				const FVector Stand(XY.X, XY.Y, GroundZ);
				FHitResult Hit; FCollisionQueryParams Q(SCENE_QUERY_STAT(HomeWalkStand), false, Pawn);
				World->LineTraceSingleByChannel(Hit, Stand + EyeOffset + FVector(0, 0, 88.f), Aim, ECC_Visibility, Q);
				if (Hit.GetActor() != Target) return false;
				HomeWalkStand = Stand;
				return true;
			};
			auto WalkLeg = [&](const FVector& Target, const FBox& Bounds, float Tol) -> int32 {
				return WalkToward(PC, Pawn, Target, Bounds, 20.f, 0, Tol);
			};
			auto FindDoorNear = [&](const FVector& Approx) -> ALakesideDoorActor* {
				ALakesideDoorActor* BestD = nullptr; float BestDist = 1e12f;
				for (TActorIterator<ALakesideDoorActor> It(World); It; ++It)
				{
					const float Dist = FVector::Dist2D(It->GetActorLocation(), Approx);
					if (Dist < BestDist) { BestDist = Dist; BestD = *It; }
				}
				return BestDist < 160.f ? BestD : nullptr;
			};
			auto ExpectedAfter = [&](int32 Stage) -> int32 {
				if (Stage <= 1) return 10;
				if (Stage == 2) return 9;
				if (Stage == 3) return 8;
				if (Stage == 4) return 7;
				if (Stage == 5) return 6;
				if (Stage == 6) return 5;
				if (Stage == 7) return 4;
				if (Stage == 8) return 3;
				if (Stage == 9) return 2;
				if (Stage == 11) return 1;
				return 0;
			};
			if (bHomeResume)
			{
				if (Age - RenoStageAt < 1.f) return true;
				if (Age - RenoStageAt > 90.f) return Fail(TEXT("resume stage timeout"));
				if (!CheckFixture(0) || !Box1->IsCleared() || !Box2->IsCleared() || !Bag->IsCleared() ||
					!DirtEntry->IsCleaned() || !DirtLiving->IsCleaned() || !DirtDining->IsCleaned() || !DirtPorch->IsCleaned() ||
					!RepairEntry->IsRepaired() || !RepairDeck->IsRepaired() || !Wall->IsFullyPainted() ||
					!Carry->IsInstalled() || !Slot->IsOccupied())
					return Fail(TEXT("restart progress"));
				if (FlowSub == 0)
				{
					const int32 R = WalkLeg(FVector(-470, -120, 36), PorchExt, 25.f);
					if (R < 0) return Fail(TEXT("resume walk to front door"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					if (!FlowFrontDoor.IsValid()) FlowFrontDoor = FindDoorNear(FVector(-410, -120, 37));
					auto* Door = FlowFrontDoor.Get();
					if (!Door) return Fail(TEXT("resume missing front door"));
					if (Door->IsOpen()) { FlowSub = 2; FlowSubAt = Age; bFlowWalkInit = false; WalkPts.Reset(); return true; }
					Face(Door->GetComponentsBoundingBox(false).GetCenter());
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - FlowSubAt >= 0.6f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				const int32 R = WalkLeg(FVector(-155, -155, 36), PorchExt, 26.f);
				if (R < 0) return Fail(TEXT("resume walk"));
				if (R == 0) return true;
				Face(Wall->GetActorTransform().TransformPosition(FVector(0, 0, 112)));
				if (!ShotReady(TEXT("homewalk_16_resume"))) return true;
				UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA resume complete home=0 balance=1120 bonus=0"));
				FPlatformMisc::RequestExit(false, TEXT("HomeWalkQA.ResumeDone"));
				return false;
			}
			if (Age - RenoStageAt > 90.f) return Fail(TEXT("stage timeout"));
			if (ProbeStage == 0)
			{
				if (Age - RenoStageAt < 1.5f) return true;
				if (!CheckFixture(11)) return Fail(TEXT("seed fixture"));
				if (!bHomeWalkStageShot) { if (!ShotReady(TEXT("homewalk_00_start"))) return true; bHomeWalkStageShot = true; }
				if (FlowSub == 0)
				{
					const int32 R = WalkLeg(FVector(-470, -120, 36), PorchExt, 25.f);
					if (R < 0) return Fail(TEXT("walk to front door"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					if (!FlowFrontDoor.IsValid()) FlowFrontDoor = FindDoorNear(FVector(-410, -120, 37));
					auto* Door = FlowFrontDoor.Get();
					if (!Door) return Fail(TEXT("missing front door"));
					if (Door->IsOpen()) { FlowSub = 2; FlowSubAt = Age; bFlowWalkInit = false; WalkPts.Reset(); return true; }
					Face(Door->GetComponentsBoundingBox(false).GetCenter());
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - FlowSubAt >= 0.6f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				const int32 R = WalkLeg(FVector(-245, -120, 36), PorchExt, 25.f);
				if (R < 0) return Fail(TEXT("walk inside front door"));
				if (R == 1) NextStage();
				return true;
			}
			if (ProbeStage == 7)
			{
				// The firewood rack moved from the pocket mouth to the island south
				// face, so the walkable route now enters the pocket on foot.
				const FVector Aim = DirtDining->GetActorLocation() + FVector(0, 0, 5);
				if (FlowSub == 0)
				{
					if (!bHomeWalkDown) { Tap(EKeys::Two); bHomeWalkDown = true; }
					const int32 R = WalkLeg(FVector(0, 0, 36), Indoor, 22.f);
					if (R < 0) return Fail(TEXT("walk to study door for dining"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					if (!FlowStudyDoor.IsValid()) FlowStudyDoor = FindDoorNear(FVector(60, 0, 37));
					auto* Door = FlowStudyDoor.Get();
					if (!Door) return Fail(TEXT("missing study door"));
					if (Door->IsOpen()) { FlowSub = 2; FlowSubAt = Age; HomeWalkActAt = Age; bFlowWalkInit = false; WalkPts.Reset(); return true; }
					Face(Door->GetComponentsBoundingBox(false).GetCenter());
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - FlowSubAt >= 0.6f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 2)
				{
					// Steer the real capsule through waypoints into the pocket, past
					// the east chair and the relocated rack, like the outdoor legs.
					if (!bHomeWalkStandReady)
					{
						// Stands inside the pocket itself: the dirt is scrubbed from
						// on foot inside the pocket, not from the corridor mouth.
						const FVector PocketStands[3] = { FVector(-80, 266, 36), FVector(-95, 238, 36), FVector(-65, 290, 36) };
						for (const FVector& Cand : PocketStands) if (FindStandAt(DirtDining, Aim, Cand)) { bHomeWalkStandReady = true; break; }
						if (!bHomeWalkStandReady) return Fail(TEXT("no clear dining pocket stand"));
						UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA dining stand at %s"), *HomeWalkStand.ToString());
					}
					// Detour north through the kitchen west corridor, along the
					// north counter front and the fridge front, to the back door
					// at (410,495), and back before scrubbing. The island to
					// north-counter band is 83 cm (island top north face Y419 to
					// counter south face Y502), so the eastward leg stays at
					// Y~460; the fridge body south face is Y499 (door trim reaches
					// ~Y492 but has no collision), keeping Y~450 clear.
					const FVector Goals[25] = { FVector(30, 80, 36), FVector(30, 170, 36), FVector(-40, 235, 36), FVector(-150, 270, 36), FVector(-205, 285, 36), FVector(-205, 360, 36), FVector(-205, 460, 36), FVector(-60, 460, 36), FVector(60, 458, 36), FVector(125, 450, 36), FVector(195, 452, 36), FVector(270, 450, 36), FVector(330, 462, 36), FVector(355, 495, 36), FVector(330, 462, 36), FVector(270, 450, 36), FVector(195, 452, 36), FVector(125, 450, 36), FVector(60, 458, 36), FVector(-60, 460, 36), FVector(-205, 460, 36), FVector(-205, 360, 36), FVector(-205, 285, 36), FVector(-150, 270, 36), HomeWalkStand };
					const FVector Goal = Goals[FMath::Clamp(HomeWalkWp, 0, 24)];
					if (HomeWalkWp == 14 && !bHomeWalkDoorShot)
					{
						// Pause movement briefly so walk sway settles before the
						// shot; capsule inertia may still drift a few cm meanwhile.
						Face(FVector(410.f, 495.f, 140.f));
						if (HomeWalkDoorAt < 0.f) HomeWalkDoorAt = Age;
						if (Age - HomeWalkDoorAt < 0.6f) return true;
						if (!ShotReady(TEXT("homewalk_07_backdoor"))) return true;
						bHomeWalkDoorShot = true;
					}
					const float D = FVector::Dist2D(Loc, Goal);
					if (D < HomeWalkBest - 10.f) { HomeWalkBest = D; HomeWalkActAt = Age; }
					if (Age - HomeWalkActAt > 5.f) return Fail(TEXT("dining waypoint walk blocked"));
					if (D <= 30.f)
					{
						UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA dining waypoint %d at %s"), HomeWalkWp, *Loc.ToString());
						++HomeWalkWp; HomeWalkBest = 1e20f; HomeWalkActAt = Age;
						if (HomeWalkWp > 24) { FlowSub = 3; FlowSubAt = Age; }
						return true;
					}
					const FVector Dir = FVector(Goal.X - Loc.X, Goal.Y - Loc.Y, 0.f).GetSafeNormal();
					PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
					Pawn->AddMovementInput(Dir, 1.f);
					return true;
				}
				if (Pawn->GetCurrentTool() != ELakesideTool::Mop) return Fail(TEXT("mop not equipped"));
				Face(Aim);
				if (!bHomeWalkPressed)
				{
					if (!bHomeWalkStageShot) { if (!ShotReady(TEXT("homewalk_07_scrubbing"))) return true; bHomeWalkStageShot = true; }
					Key(EKeys::LeftMouseButton, IE_Pressed); bHomeWalkPressed = true;
				}
				if (DirtDining->IsCleaned())
				{
					Key(EKeys::LeftMouseButton, IE_Released); bHomeWalkPressed = false;
					if (!CheckFixture(4)) return Fail(TEXT("dining dirt count"));
					NextStage();
				}
				return true;
			}
			if (ProbeStage == 1 || ProbeStage == 5 || ProbeStage == 11)
			{
				ALakesideDirtActor* Dirt = ProbeStage == 1 ? DirtEntry : ProbeStage == 5 ? DirtLiving : DirtPorch;
				const FVector Aim = Dirt->GetActorLocation() + FVector(0, 0, 5);
				if (FlowSub == 0)
				{
					if (!bHomeWalkDown) { Tap(EKeys::Two); bHomeWalkDown = true; }
					if (!bHomeWalkStandReady)
					{
						if (!FindStand(Dirt, Aim)) return Fail(TEXT("no clear dirt stand"));
						bHomeWalkStandReady = true;
					}
					const int32 R = WalkLeg(HomeWalkStand, ProbeStage == 11 ? PorchExt : Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to dirt"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (Pawn->GetCurrentTool() != ELakesideTool::Mop) return Fail(TEXT("mop not equipped"));
				Face(Aim);
				if (!bHomeWalkPressed)
				{
					if (!bHomeWalkStageShot)
					{
						const TCHAR* ShotName = ProbeStage == 1 ? TEXT("homewalk_01_scrubbing") : ProbeStage == 11 ? TEXT("homewalk_11_porch_scrubbing") : nullptr;
						if (ShotName && !ShotReady(ShotName)) return true;
						bHomeWalkStageShot = true;
					}
					Key(EKeys::LeftMouseButton, IE_Pressed); bHomeWalkPressed = true;
				}
				if (Dirt->IsCleaned())
				{
					Key(EKeys::LeftMouseButton, IE_Released); bHomeWalkPressed = false;
					if (!CheckFixture(ExpectedAfter(ProbeStage))) return Fail(TEXT("dirt count"));
					NextStage();
				}
				return true;
			}
			if (ProbeStage == 2 || ProbeStage == 12)
			{
				ALakesideRepairSpotActor* Spot = ProbeStage == 2 ? RepairEntry : RepairDeck;
				const FVector Aim = Spot->GetActorLocation() + FVector(0, 0, 5);
				if (FlowSub == 0)
				{
					if (!bHomeWalkDown) { Tap(EKeys::Three); bHomeWalkDown = true; }
					if (!bHomeWalkStandReady)
					{
						if (!FindStand(Spot, Aim)) return Fail(TEXT("no clear repair stand"));
						bHomeWalkStandReady = true;
					}
					const int32 R = WalkLeg(HomeWalkStand, ProbeStage == 12 ? PorchExt : Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to repair"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; HomeWalkActAt = Age; }
					return true;
				}
				if (Pawn->GetCurrentTool() != ELakesideTool::Hammer) return Fail(TEXT("hammer not equipped"));
				Face(Aim);
				if (Age - HomeWalkActAt >= 0.4f) { Key(EKeys::LeftMouseButton, IE_Pressed); Key(EKeys::LeftMouseButton, IE_Released); HomeWalkActAt = Age; }
				if (Spot->IsRepaired())
				{
					if (!CheckFixture(ExpectedAfter(ProbeStage))) return Fail(TEXT("repair count"));
					NextStage();
				}
				return true;
			}
			if (ProbeStage == 3 || ProbeStage == 4 || ProbeStage == 8)
			{
				ALakesideTrashActor* Trash = ProbeStage == 3 ? Box1 : ProbeStage == 4 ? Box2 : Bag;
				const FVector Center = Trash->GetComponentsBoundingBox(true).GetCenter();
				if (FlowSub == 0)
				{
					if (!bHomeWalkDown) { Tap(EKeys::One); bHomeWalkDown = true; }
					if (!bHomeWalkStandReady)
					{
						if (!FindStand(Trash, Center)) return Fail(TEXT("no clear trash stand"));
						bHomeWalkStandReady = true;
					}
					const int32 R = WalkLeg(HomeWalkStand, Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to trash"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Hand) return Fail(TEXT("hand not equipped"));
					Face(Center);
					if (Pawn->GetHeldTrash() == Trash)
					{
						if (ProbeStage == 3 && !bHomeWalkStageShot) { if (!ShotReady(TEXT("homewalk_03_box1_held"))) return true; bHomeWalkStageShot = true; }
						FlowSub = 2; FlowSubAt = Age; bFlowWalkInit = false; WalkPts.Reset();
						return true;
					}
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Trash && Age - FlowSubAt >= 0.4f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 2)
				{
					const int32 R = WalkLeg(FVector(-215, 95, 36), Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to bin"));
					if (R == 1) { FlowSub = 3; FlowSubAt = Age; }
					return true;
				}
				Face(Bin->GetDropTargetLocation());
				if (Trash->IsCleared() && !Pawn->GetHeldTrash())
				{
					if (!CheckFixture(ExpectedAfter(ProbeStage))) return Fail(TEXT("trash count"));
					NextStage(); return true;
				}
				if (Pawn->GetInteractComponent()->GetFocusedActor() == Bin && Age - FlowSubAt >= 0.8f) { Tap(EKeys::E); FlowSubAt = Age; }
				return true;
			}
			if (ProbeStage == 6)
			{
				auto StripPoint = [&](int32 Strip) -> FVector {
					const float Y = -Wall->WallDimensions.Y * .5f + (Strip + .5f) * Wall->WallDimensions.Y / Wall->GetTotalStripCount();
					return Wall->GetActorTransform().TransformPosition(FVector(0, Y, 112));
				};
				if (FlowSub == 0)
				{
					if (!bHomeWalkDown) { Tap(EKeys::Four); bHomeWalkDown = true; }
					const int32 R = WalkLeg(FVector(-155, -155, 36), Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to paint wall"));
					if (R == 1) { FlowSub = 1; }
					return true;
				}
				if (Pawn->GetCurrentTool() != ELakesideTool::Roller) return Fail(TEXT("roller not equipped"));
				if (HomeWalkStrip == 2 && !bHomeWalkStageShot) { if (!ShotReady(TEXT("homewalk_06_paint_mid"))) return true; bHomeWalkStageShot = true; }
				if (HomeWalkStrip >= Wall->GetTotalStripCount())
				{
					if (!CheckFixture(5)) return Fail(TEXT("paint count"));
					NextStage(); return true;
				}
				Face(StripPoint(HomeWalkStrip));
				if (!bHomeWalkPressed) { Key(EKeys::LeftMouseButton, IE_Pressed); bHomeWalkPressed = true; }
				if (Wall->GetPaintedStripCount() > HomeWalkStrip)
				{
					Key(EKeys::LeftMouseButton, IE_Released); bHomeWalkPressed = false;
					++HomeWalkStrip;
				}
				return true;
			}
			if (ProbeStage == 9)
			{
				const FVector CarryAim = Carry->GetActorLocation() + FVector(0, 0, 25);
				if (FlowSub == 0)
				{
					if (!bHomeWalkStandReady)
					{
						// The rack now stands against the island south face; pick it
						// up from directly in front of it.
						if (!FindStandAt(Carry, CarryAim, FVector(20, 220, 36)) && !FindStand(Carry, CarryAim))
							return Fail(TEXT("no clear carry stand"));
						bHomeWalkStandReady = true;
						UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA carry stand at %s"), *HomeWalkStand.ToString());
					}
					// Steer the real capsule: around the slat screen west end, then
					// north through its east gap to the island south face.
					const FVector Goals[4] = { FVector(-250, -170, 36), FVector(0, -120, 36), FVector(30, 80, 36), HomeWalkStand };
					const FVector Goal = Goals[FMath::Clamp(HomeWalkWp, 0, 3)];
					const float D = FVector::Dist2D(Loc, Goal);
					if (D < HomeWalkBest - 10.f) { HomeWalkBest = D; HomeWalkActAt = Age; }
					if (Age - HomeWalkActAt > 6.f) return Fail(TEXT("walk to firewood blocked"));
					if (D <= 30.f)
					{
						UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA carry waypoint %d at %s"), HomeWalkWp, *Loc.ToString());
						++HomeWalkWp; HomeWalkBest = 1e20f; HomeWalkActAt = Age;
						if (HomeWalkWp > 3) { FlowSub = 1; FlowSubAt = Age; }
						return true;
					}
					const FVector Dir = FVector(Goal.X - Loc.X, Goal.Y - Loc.Y, 0.f).GetSafeNormal();
					PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
					Pawn->AddMovementInput(Dir, 1.f);
					return true;
				}
				if (FlowSub == 1)
				{
					Face(CarryAim);
					if (Pawn->GetCarriedItem() == Carry)
					{
						HomeWalkCarryFrom = Loc;
						FlowSub = 2; FlowSubAt = Age; HomeWalkWp = 0; HomeWalkBest = 1e20f; HomeWalkActAt = Age;
						bFlowWalkInit = false; WalkPts.Reset();
						UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA firewood picked up at %s"), *Loc.ToString());
						return true;
					}
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Carry && Age - FlowSubAt >= 0.4f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 2)
				{
					if (!bHomeWalkStageShot && FVector::Dist2D(Loc, HomeWalkCarryFrom) > 250.f)
					{
						if (!ShotReady(TEXT("homewalk_09_carrying"))) return true;
						bHomeWalkStageShot = true;
					}
					if (HomeWalkWp == 0)
					{
						// Leave the island face for the corridor, then take the A* south leg.
						const FVector Goal(30, 120, 36);
						const float D = FVector::Dist2D(Loc, Goal);
						if (D < HomeWalkBest - 10.f) { HomeWalkBest = D; HomeWalkActAt = Age; }
						if (Age - HomeWalkActAt > 6.f) return Fail(TEXT("carry walk to mouth blocked"));
						if (D <= 30.f) { HomeWalkWp = 1; HomeWalkActAt = Age; bFlowWalkInit = false; WalkPts.Reset(); return true; }
						const FVector Dir = FVector(Goal.X - Loc.X, Goal.Y - Loc.Y, 0.f).GetSafeNormal();
						PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
						Pawn->AddMovementInput(Dir, 1.f);
						return true;
					}
					const int32 R = WalkLeg(FVector(-22, -390, 36), Indoor, 26.f);
					if (R < 0) return Fail(TEXT("carry walk to fireplace"));
					if (R == 1) { FlowSub = 3; FlowSubAt = Age; }
					return true;
				}
				Face(Slot->GetActorLocation());
				if (Carry->IsInstalled() && !Pawn->GetCarriedItem())
				{
					if (!ShotReady(TEXT("homewalk_09_installed"))) return true;
					if (!CheckFixture(2)) return Fail(TEXT("carry count"));
					NextStage(); return true;
				}
				if (Pawn->GetInteractComponent()->GetFocusedActor() == Slot && Age - FlowSubAt >= 0.8f) { Tap(EKeys::E); FlowSubAt = Age; }
				return true;
			}
			if (ProbeStage == 10)
			{
				if (FlowSub == 0)
				{
					const int32 R = WalkLeg(FVector(-320, -120, 36), Indoor, 26.f);
					if (R < 0) return Fail(TEXT("walk to front door"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (!FlowFrontDoor.IsValid()) FlowFrontDoor = FindDoorNear(FVector(-410, -120, 37));
				auto* Door = FlowFrontDoor.Get();
				if (!Door) return Fail(TEXT("missing front door"));
				if (Door->IsOpen()) { if (!CheckFixture(2)) return Fail(TEXT("door count")); NextStage(); return true; }
				Face(Door->GetComponentsBoundingBox(false).GetCenter());
				if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - FlowSubAt >= 0.6f) { Tap(EKeys::E); FlowSubAt = Age; }
				return true;
			}
			if (ProbeStage == 13)
			{
				const int32 R = WalkLeg(FVector(-320, -120, 36), PorchExt, 26.f);
				if (R < 0) return Fail(TEXT("walk back inside"));
				if (R == 1) { if (!CheckFixture(0)) return Fail(TEXT("reentry count")); NextStage(); }
				return true;
			}
			if (ProbeStage == 14)
			{
				if (FlowSub == 0)
				{
					const int32 R = WalkLeg(FVector(0, 0, 36), Indoor, 22.f);
					if (R < 0) return Fail(TEXT("walk to study door"));
					if (R == 1) { FlowSub = 1; FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					if (!FlowStudyDoor.IsValid()) FlowStudyDoor = FindDoorNear(FVector(60, 0, 37));
					auto* Door = FlowStudyDoor.Get();
					if (!Door) return Fail(TEXT("missing study door"));
					if (Door->IsOpen()) { FlowSub = 2; FlowSubAt = Age; bFlowWalkInit = false; WalkPts.Reset(); return true; }
					Face(Door->GetComponentsBoundingBox(false).GetCenter());
					if (Pawn->GetInteractComponent()->GetFocusedActor() == Door && Age - FlowSubAt >= 0.6f) { Tap(EKeys::E); FlowSubAt = Age; }
					return true;
				}
				if (FlowSub == 2)
				{
					const int32 R = WalkLeg(FVector(195, -60, 36), Indoor, 30.f);
					if (R < 0) return Fail(TEXT("walk to desk"));
					if (R == 1) { FlowSub = 3; FlowSubAt = Age; }
					return true;
				}
				Face(FVector(342, 42, 110));
				if (Age - FlowSubAt < 0.8f) return true;
				if (!ShotReady(TEXT("homewalk_14_desk"))) return true;
				if (HUD->GetCommissionNextAction() != TEXT("工钱已到账，去书房电脑挑选家具")) return Fail(TEXT("guide at desk"));
				if (!CheckFixture(0)) return Fail(TEXT("desk count"));
				NextStage(); return true;
			}
			if (ProbeStage == 15)
			{
				if (FlowSub == 0)
				{
					Face(FVector(342, 42, 110));
					if (HUD->IsDesktopOpen())
					{
						if (HUD->GetOsPageIndex() != 0) return Fail(TEXT("computer page"));
						FlowSub = 1; FlowSubAt = Age; return true;
					}
					if (Age - HomeWalkActAt >= 0.5f) { Tap(EKeys::F); HomeWalkActAt = Age; }
					return true;
				}
				if (FlowSub == 1)
				{
					Face(FVector(342, 42, 110));
					if (Age - FlowSubAt < 0.8f) return true;
					if (!WidgetTreeHasText(HUD->GetRootWidget(), TEXT("本次到账 ¥1200")) ||
						!WidgetTreeHasText(HUD->GetRootWidget(), TEXT("交房时小屋还有家务未完成，本次没有讲究奖金\n拖把和修补锤已升到二级，擦洗和敲钉更快了\n回家看看湖对面，棚屋的灯已经亮了")))
						return Fail(TEXT("mail text"));
					if (!ShotReady(TEXT("homewalk_15_mail"))) return true;
					FlowSub = 2; FlowSubAt = Age; HomeWalkActAt = Age; return true;
				}
				if (!HUD->IsDesktopOpen() && !PC->bShowMouseCursor && !PC->IsMoveInputIgnored() && !PC->IsLookInputIgnored())
				{
					if (!CheckFixture(0)) return Fail(TEXT("computer close count"));
					NextStage(); return true;
				}
				if (Age - HomeWalkActAt >= 0.5f) { Tap(EKeys::Escape); HomeWalkActAt = Age; }
				return true;
			}
			if (ProbeStage == 16)
			{
				const FVector Target(110, -40, 36);
				if (FVector::Dist2D(Loc, Target) > 30.f)
				{
					if (Age - RenoStageAt > 20.f) return Fail(TEXT("final walk timeout"));
					const FVector Dir = FVector(Target.X - Loc.X, Target.Y - Loc.Y, 0.f).GetSafeNormal();
					PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
					Pawn->AddMovementInput(Dir, 1.f);
					return true;
				}
				if (!CheckFixture(0)) return Fail(TEXT("final count"));
				UE_LOG(LogLakeside, Display, TEXT("HomeWalkQA complete resume=0 home=0 balance=1120 bonus=0 travel=%.0f"), HomeWalkTravelCm);
				FPlatformMisc::RequestExit(false, TEXT("HomeWalkQA.Done"));
				return false;
			}
			return Fail(TEXT("invalid stage"));
		}

		bool TickPaintFeelShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* Reno = World ? World->GetSubsystem<ULakesideRenovationSubsystem>() : nullptr;
			ALakesidePaintWallActor* Wall = nullptr;
			for (TActorIterator<ALakesidePaintWallActor> It(World); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			}
			if (!World || !Reno || !Wall)
			{
				UE_LOG(LogLakeside, Error, TEXT("PaintFeelQA missing world or wall"));
				FPlatformMisc::RequestExit(false, TEXT("PaintFeelQA.Failed"));
				return false;
			}
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Tap = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			auto AimStripAt = [&](int32 Strip, float HeightFrac)
			{
				const float LocalY = -Wall->WallDimensions.Y * 0.5f +
					(Strip + 0.5f) * Wall->WallDimensions.Y / Wall->GetTotalStripCount();
				const float LocalZ = Wall->WallDimensions.Z * FMath::Clamp(HeightFrac, 0.03f, 0.97f);
				const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
				PC->SetControlRotation((Wall->GetActorTransform().TransformPosition(FVector(0, LocalY, LocalZ)) - Eye).Rotation());
			};
			auto Fail = [&](const TCHAR* Why)
			{
				Key(EKeys::LeftMouseButton, IE_Released);
				UE_LOG(LogLakeside, Error, TEXT("PaintFeelQA failed stage=%d frame=%d why=%s p0=%.4f"),
					ProbeStage, ProbeFrame, Why, Wall->GetStripProgress(0));
				FPlatformMisc::RequestExit(false, TEXT("PaintFeelQA.Failed"));
				return false;
			};
			auto NextStage = [&]()
			{
				++ProbeStage; ProbeFrame = 0; PaintSubStep = 0; PaintSubStepFrame = 0;
				bRequestedShot = false; RenoStageAt = Age;
				return true;
			};
			auto CheckRollerWhole = [&]() -> bool
			{
				UStaticMeshComponent* Whole = Pawn->GetToolHandleMeshComponent();
				UStaticMeshComponent* Sleeve = Pawn->GetToolHeadMeshComponent();
				UStaticMeshComponent* Frame = Pawn->GetToolFrameMeshComponent();
				if (!Whole || !Sleeve || !Frame) return Fail(TEXT("roller whole or sleeve component missing"));
				UStaticMesh* WholeMesh = Whole->GetStaticMesh();
				if (!WholeMesh || !WholeMesh->GetPathName().Contains(TEXT("Roller.Roller")))
					return Fail(TEXT("roller whole Fab mesh not loaded"));
				if (Frame->IsVisible())
					return Fail(TEXT("roller frame fallback visible on Fab path"));
				UStaticMesh* SleeveMesh = Sleeve->GetStaticMesh();
				if (!SleeveMesh || !SleeveMesh->GetPathName().Contains(TEXT("/Engine/BasicShapes/Cylinder")))
					return Fail(TEXT("roller sleeve not engine cylinder"));
				if (!Whole->IsVisible() || !Sleeve->IsVisible())
					return Fail(TEXT("roller whole or sleeve not visible"));
				UCameraComponent* Cam = Pawn->GetFirstPersonCamera();
				if (!Cam) return Fail(TEXT("first person camera missing"));
				UGameViewportClient* GameViewport = (PC && PC->GetWorld()) ? PC->GetWorld()->GetGameViewport() : nullptr;
				if (!GameViewport || !GameViewport->Viewport) return Fail(TEXT("game viewport missing"));
				const FIntPoint ViewSize = GameViewport->Viewport->GetSizeXY();
				const float Aspect = (ViewSize.X > 0 && ViewSize.Y > 0) ? float(ViewSize.X) / float(ViewSize.Y) : 1.7778f;
				const float TanH = FMath::Tan(FMath::DegreesToRadians(Cam->FieldOfView * 0.5f));
				const float TanV = TanH / Aspect;
				if (TanH <= KINDA_SMALL_NUMBER || TanV <= KINDA_SMALL_NUMBER) return Fail(TEXT("camera fov tangent invalid"));
				const FTransform CamInv = Cam->GetComponentToWorld().Inverse();
				const FTransform WholeToWorld = Whole->GetComponentToWorld();
				const FBoxSphereBounds LocalBounds = WholeMesh->GetBounds();
				float MinNDCX = 1e9f, MaxNDCX = -1e9f, MinNDCY = 1e9f, MaxNDCY = -1e9f;
				int32 InView = 0;
				for (int32 Corner = 0; Corner < 8; ++Corner)
				{
					const FVector Local(
						LocalBounds.Origin.X + ((Corner & 1) ? LocalBounds.BoxExtent.X : -LocalBounds.BoxExtent.X),
						LocalBounds.Origin.Y + ((Corner & 2) ? LocalBounds.BoxExtent.Y : -LocalBounds.BoxExtent.Y),
						LocalBounds.Origin.Z + ((Corner & 4) ? LocalBounds.BoxExtent.Z : -LocalBounds.BoxExtent.Z));
					const FVector CamSpace = CamInv.TransformPosition(WholeToWorld.TransformPosition(Local));
					if (CamSpace.X <= 1.0f) continue;
					const float NDCX = (CamSpace.Y / CamSpace.X) / TanH;
					const float NDCY = (CamSpace.Z / CamSpace.X) / TanV;
					MinNDCX = FMath::Min(MinNDCX, NDCX); MaxNDCX = FMath::Max(MaxNDCX, NDCX);
					MinNDCY = FMath::Min(MinNDCY, NDCY); MaxNDCY = FMath::Max(MaxNDCY, NDCY);
					if (FMath::Abs(NDCX) <= 0.98f && FMath::Abs(NDCY) <= 0.98f) ++InView;
				}
				const FVector DrumCenter = WholeToWorld.TransformPosition(FVector(-1.0f, 0.0f, 27.95f));
				const FVector SleeveCenter = Sleeve->GetComponentToWorld().TransformPosition(FVector::ZeroVector);
				const float CenterDist = FVector::Dist(DrumCenter, SleeveCenter);
				const FVector DrumAxis = WholeToWorld.TransformVector(FVector(1.0f, 0.0f, 0.0f)).GetSafeNormal();
				const FVector SleeveAxis = Sleeve->GetComponentToWorld().TransformVector(FVector(0.0f, 0.0f, 1.0f)).GetSafeNormal();
				const float AxisDot = FMath::Abs(FVector::DotProduct(DrumAxis, SleeveAxis));
				UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA roller whole mesh=%s corners=%d/8 ndcX[%.2f,%.2f] ndcY[%.2f,%.2f] sleeveDist=%.2f axisDot=%.3f"),
					*WholeMesh->GetPathName(), InView, MinNDCX, MaxNDCX, MinNDCY, MaxNDCY, CenterDist, AxisDot);
				if (InView < 8) return Fail(TEXT("roller whole bounds outside viewport"));
				if (CenterDist > 2.0f) return Fail(TEXT("roller sleeve off drum centre"));
				if (AxisDot < 0.95f) return Fail(TEXT("roller sleeve axis off drum"));
				return true;
			};
			auto RequestShot = [&](const TCHAR* Name)
			{
				FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
				bRequestedShot = true;
				return true;
			};
			if (ProbeFrame == 0) RenoStageAt = Age;
			++ProbeFrame;
			if (bRequestedShot)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				return NextStage();
			}

			if (ProbeStage == 0)
			{
				if (ProbeFrame == 1)
				{
					Wall->ResetWallState();
					const FVector StripLocal(0, -Wall->WallDimensions.Y * 0.5f + 0.5f * Wall->WallDimensions.Y / Wall->GetTotalStripCount(), 0.0f);
					const FVector StripWorld = Wall->GetActorTransform().TransformPosition(StripLocal);
					const FVector FaceNormal = Wall->GetActorTransform().TransformVector(FVector(1.0, 0.0, 0.0)).GetSafeNormal();
					Pawn->SetActorLocation(StripWorld + FaceNormal * 215.0f - FVector(0.0, 0.0, 88.0f - 112.0f), false, nullptr, ETeleportType::TeleportPhysics);
					UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA cam=%s strip0world=%s normal=%s"), *Pawn->GetFirstPersonCamera()->GetComponentLocation().ToString(), *StripWorld.ToString(), *FaceNormal.ToString());
					Tap(EKeys::Four);
				}
				AimStripAt(0, 0.50f);
				if (Age - RenoStageAt < 1.2f || ProbeFrame < 30) return true;
				if (Pawn->GetCurrentTool() != ELakesideTool::Roller) return Fail(TEXT("key 4 did not equip roller"));
				if (!CheckRollerWhole()) return false;
				return RequestShot(TEXT("paint_feel_0_before"));
			}
			if (ProbeStage == 1)
			{
				if (PaintSubStep == 1)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Hammer)
					{
						if (ProbeFrame > 120) return Fail(TEXT("key 3 did not equip hammer"));
						return true;
					}
					if (Pawn->GetToolHeadMeshComponent() && Pawn->GetToolHeadMeshComponent()->IsVisible())
						return Fail(TEXT("roller sleeve stayed visible on hammer"));
					Tap(EKeys::Four);
					PaintSubStep = 2;
					return true;
				}
				if (PaintSubStep == 2)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Roller)
					{
						if (ProbeFrame > 180) return Fail(TEXT("key 4 did not re-equip roller"));
						return true;
					}
					UStaticMeshComponent* H = Pawn->GetToolHeadMeshComponent();
					auto* HM = H ? Cast<UMaterialInstanceDynamic>(H->GetMaterial(0)) : nullptr;
					if (!HM || !H->IsVisible()) return Fail(TEXT("roller sleeve missing after re-equip"));
					const FLinearColor SC = HM->K2_GetVectorParameterValue(TEXT("Color"));
					const FLinearColor TC = Pawn->GetCurrentPaintColor();
					if (FMath::Abs(SC.R - TC.R) + FMath::Abs(SC.G - TC.G) + FMath::Abs(SC.B - TC.B) > 0.02f)
						return Fail(TEXT("re-equipped roller sleeve color mismatch"));
					if (!CheckRollerWhole()) return false;
					return NextStage();
				}
				if (ProbeFrame == 2 || ProbeFrame == 6 || ProbeFrame == 10) Tap(EKeys::C);
				if (ProbeFrame < 16) return true;
				if (Pawn->GetCurrentPaintName().ToString() != TEXT("湖蓝灰")) return Fail(TEXT("did not select lake blue"));
				UStaticMeshComponent* Head = Pawn->GetToolHeadMeshComponent();
				if (!Head || !Head->IsVisible()) return Fail(TEXT("roller sleeve not visible"));
				auto* MID = Cast<UMaterialInstanceDynamic>(Head->GetMaterial(0));
				if (!MID) return Fail(TEXT("roller sleeve MID missing"));
				const FLinearColor SleeveCol = MID->K2_GetVectorParameterValue(TEXT("Color"));
				const FLinearColor Target = Pawn->GetCurrentPaintColor();
				if (FMath::Abs(SleeveCol.R - Target.R) + FMath::Abs(SleeveCol.G - Target.G) + FMath::Abs(SleeveCol.B - Target.B) > 0.02f)
				{
					UE_LOG(LogLakeside, Error, TEXT("PaintFeelQA sleeve=(%.3f,%.3f,%.3f) target=(%.3f,%.3f,%.3f)"),
						SleeveCol.R, SleeveCol.G, SleeveCol.B, Target.R, Target.G, Target.B);
					return Fail(TEXT("roller sleeve color mismatch"));
				}
				UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA sleeve color matched paint: %.3f %.3f %.3f"), SleeveCol.R, SleeveCol.G, SleeveCol.B);
				if (!CheckRollerWhole()) return false;
				return NextStage();
			}
			if (ProbeStage == 2)
			{
				AimStripAt(0, 0.25f);
				const float P = Wall->GetStripProgress(0);
				if (P < 0.20f)
				{
					Key(EKeys::LeftMouseButton, IE_Pressed);
					if (Age - RenoStageAt > 8.0f) return Fail(TEXT("partial paint timeout"));
					return true;
				}
				Key(EKeys::LeftMouseButton, IE_Released);
				PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
				UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA partial strip0 p=%.4f"), P);
				return NextStage();
			}
			if (ProbeStage == 3)
			{
				AimStripAt(0, 0.32f);
				if (ProbeFrame < 25) return true;
				return RequestShot(TEXT("paint_feel_1_spread_partial"));
			}
			if (ProbeStage == 4)
			{
				if (ProbeFrame == 1) PaintSubStepFrame = FMath::RoundToInt(Age * 1000.0f);
				UStaticMeshComponent* StripMesh = nullptr;
				for (UStaticMeshComponent* M : TInlineComponentArray<UStaticMeshComponent*>(Wall))
				{
					if (M->GetName() == TEXT("PaintStrip_0")) StripMesh = M;
				}
				if (!StripMesh) return Fail(TEXT("PaintStrip_0 component missing"));
				auto* MID = Cast<UMaterialInstanceDynamic>(StripMesh->GetMaterial(0));
				if (!MID) return Fail(TEXT("PaintStrip_0 MID missing"));
				const float W = MID->K2_GetScalarParameterValue(TEXT("Wetness"));
				if (Age - (PaintSubStepFrame / 1000.0f) < 2.4f) return true;
				if (W > 0.25f)
				{
					UE_LOG(LogLakeside, Error, TEXT("PaintFeelQA wetness did not decay: %.3f"), W);
					return Fail(TEXT("wetness not decaying"));
				}
				UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA wetness decayed to %.3f"), W);
				return NextStage();
			}
			if (ProbeStage == 5)
			{
				// Paint remaining strips sequentially: advance PaintSubStep only after IE_Released processed.
				if (PaintSubStep >= 6)
				{
					Key(EKeys::LeftMouseButton, IE_Released);
					if (!Wall->IsFullyPainted()) return Fail(TEXT("wall not fully painted after 6 strips"));
					return NextStage();
				}
				if (PaintSubStepFrame > 0 && ProbeFrame < PaintSubStepFrame + 3)
				{
					return true;
				}
				const int32 TargetStrip = PaintSubStep;
				AimStripAt(TargetStrip, 0.45f);
				if (Wall->IsStripCovered(TargetStrip))
				{
					Key(EKeys::LeftMouseButton, IE_Released);
					PaintSubStep++;
					PaintSubStepFrame = ProbeFrame;
					return true;
				}
				Key(EKeys::LeftMouseButton, IE_Pressed);
				if (Age - RenoStageAt > 20.0f) return Fail(TEXT("full paint timeout"));
				return true;
			}
			if (ProbeStage == 6)
			{
				if (ProbeFrame == 1)
				{
					const FVector FaceNormal = Wall->GetActorTransform().TransformVector(FVector(1.0, 0.0, 0.0)).GetSafeNormal();
					const FVector CenterBase = Wall->GetActorTransform().TransformPosition(FVector(0, 0, 0));
					Pawn->SetActorLocation(CenterBase + FaceNormal * 320.0f - FVector(0, 0, 40.0f), false, nullptr, ETeleportType::TeleportPhysics);
				}
				const FVector Center = Wall->GetActorTransform().TransformPosition(FVector(0, 0, 112.0f));
				PC->SetControlRotation((Center - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (!Wall->IsFullyPainted()) return Fail(TEXT("wall not fully painted"));
				if (ProbeFrame < 25) return true;
				return RequestShot(TEXT("paint_feel_2_blue_done"));
			}
			if (ProbeStage == 7)
			{
				if (ProbeFrame == 2) Tap(EKeys::C);
				if (ProbeFrame < 8) return true;
				if (Pawn->GetCurrentPaintName().ToString() != TEXT("原木暖褐")) return Fail(TEXT("did not select warm brown"));
				UStaticMeshComponent* Head = Pawn->GetToolHeadMeshComponent();
				auto* MID = Head ? Cast<UMaterialInstanceDynamic>(Head->GetMaterial(0)) : nullptr;
				if (!MID) return Fail(TEXT("sleeve MID missing after C"));
				const FLinearColor SleeveCol = MID->K2_GetVectorParameterValue(TEXT("Color"));
				if (FMath::Abs(SleeveCol.R - 0.24f) > 0.02f || FMath::Abs(SleeveCol.G - 0.14f) > 0.02f)
				{
					UE_LOG(LogLakeside, Error, TEXT("PaintFeelQA brown sleeve=(%.3f,%.3f,%.3f)"), SleeveCol.R, SleeveCol.G, SleeveCol.B);
					return Fail(TEXT("sleeve did not update to warm brown"));
				}
				if (!CheckRollerWhole()) return false;
				return RequestShot(TEXT("paint_feel_3_brown_sleeve"));
			}
			if (ProbeStage == 8)
			{
				UE_LOG(LogLakeside, Display, TEXT("PaintFeelQA complete"));
				FPlatformMisc::RequestExit(false, TEXT("PaintFeelQA.Done"));
				return false;
			}
			return NextStage();
		}

		bool TickPaintPersistShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			ALakesidePaintWallActor* Wall = nullptr;
			for (TActorIterator<ALakesidePaintWallActor> It(World); It; ++It)
			{
				if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			}
			if (!Wall || !Save || !Reno || !HUD)
			{
				UE_LOG(LogLakeside, Error, TEXT("PaintPersistQA missing wall or subsystems"));
				FPlatformMisc::RequestExit(false, TEXT("PaintPersistQA.Failed"));
				return false;
			}
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			auto Tap = [&Key](FKey K) { Key(K, IE_Pressed); Key(K, IE_Released); };
			auto AimStrip = [&](int32 Strip)
			{
				const float LocalY = -Wall->WallDimensions.Y * 0.5f +
					(Strip + 0.5f) * Wall->WallDimensions.Y / Wall->GetTotalStripCount();
				const FVector Eye = Pawn->GetFirstPersonCamera()->GetComponentLocation();
				PC->SetControlRotation((Wall->GetActorTransform().TransformPosition(FVector(0, LocalY, 112)) - Eye).Rotation());
			};
			auto WeatheringVisible = [&]() -> int32
			{
				int32 Visible = 0;
				for (UStaticMeshComponent* Mesh : TInlineComponentArray<UStaticMeshComponent*>(Wall))
				{
					if (Mesh->GetName().StartsWith(TEXT("WallWeathering_")) && Mesh->IsVisible()) ++Visible;
				}
				return Visible;
			};
			auto ColorDist = [](const FLinearColor& A, const FLinearColor& B) -> float
			{
				return FMath::Sqrt(FMath::Square(A.R - B.R) + FMath::Square(A.G - B.G) + FMath::Square(A.B - B.B));
			};
			auto Fail = [&](const TCHAR* Why)
			{
				Key(EKeys::LeftMouseButton, IE_Released);
				UE_LOG(LogLakeside, Error, TEXT("PaintPersistQA failed phase=%d stage=%d frame=%d why=%s progress0=%.4f painted=%d full=%d home=%d"),
					bPaintResume ? 1 : 0, ProbeStage, ProbeFrame, Why, Wall->GetStripProgress(0),
					Wall->GetPaintedStripCount(), Wall->IsFullyPainted() ? 1 : 0, Reno->GetHomeRemainingCount());
				FPlatformMisc::RequestExit(false, TEXT("PaintPersistQA.Failed"));
				return false;
			};
			auto NextStage = [&]()
			{
				++ProbeStage; ProbeFrame = 0; PaintSubStep = 0; PaintSubStepFrame = 0;
				bRequestedShot = false; RenoStageAt = Age;
				return true;
			};
			auto RequestShot = [&](const TCHAR* Name)
			{
				FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
				bRequestedShot = true;
				return true;
			};

			const FName WallLabel(*Wall->GetActorNameOrLabel());
			const FLinearColor LakeBlue = Reno->GetPaintSwatches().IsValidIndex(3) ? Reno->GetPaintSwatches()[3].Color : FLinearColor::Blue;
			const FLinearColor WarmBrown = Reno->GetPaintSwatches().IsValidIndex(4) ? Reno->GetPaintSwatches()[4].Color : FLinearColor::Yellow;
			const FLinearColor WarmWhite = Reno->GetPaintSwatches().IsValidIndex(0) ? Reno->GetPaintSwatches()[0].Color : FLinearColor::White;

			if (ProbeFrame == 0) RenoStageAt = Age;
			++ProbeFrame;
			if (bRequestedShot)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				return NextStage();
			}

			if (!bPaintResume)
			{
				if (ProbeStage == 0)
				{
					if (ProbeFrame == 1)
					{
						Pawn->SetActorLocation(FVector(-155, -155, 124), false, nullptr, ETeleportType::TeleportPhysics);
						Tap(EKeys::Four);
					}
					AimStrip(0);
					if (Age - RenoStageAt < 0.4f || ProbeFrame < 8) return true;
					if (Pawn->GetCurrentTool() != ELakesideTool::Roller) return Fail(TEXT("key 4 did not equip roller"));
					if (Wall->GetPaintedStripCount() != 0 || Wall->IsFullyPainted() || WeatheringVisible() != 6) return Fail(TEXT("initial wall not unpainted"));
					if (Pawn->GetInteractComponent()->GetFocusedActor() != Wall ||
						!Pawn->GetInteractComponent()->GetFocusedPrompt().ToString().Contains(TEXT("已刷 0 条，还剩 6 条")))
					{
						UE_LOG(LogLakeside, Error, TEXT("PaintPersistQA prompt='%s'"),
							*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
						return Fail(TEXT("initial prompt progress missing"));
					}
					PaintExpectedHome = Reno->GetHomeRemainingCount();
					UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA home_start=%d"), PaintExpectedHome);
					return RequestShot(TEXT("paint_00_unpainted"));
				}
				if (ProbeStage == 1)
				{
					if (ProbeFrame == 2 || ProbeFrame == 5 || ProbeFrame == 8) Tap(EKeys::C);
					if (ProbeFrame < 14) return true;
					if (Pawn->GetCurrentPaintName().ToString() != TEXT("湖蓝灰") || Save->GetSelectedPaintIndex() != 3)
						return Fail(TEXT("three C presses did not select lake blue"));
					if (!Pawn->GetToolDetailText().ToString().Contains(TEXT("当前漆色 湖蓝灰"))) return Fail(TEXT("roller detail text"));
					return NextStage();
				}
				if (ProbeStage >= 2 && ProbeStage <= 8)
				{
					const int32 Strip = (ProbeStage == 2) ? 0 : (ProbeStage == 3) ? 1 :
						(ProbeStage == 4 || ProbeStage == 5) ? 2 : ProbeStage - 3;
					const bool bPartialOnly = (ProbeStage == 4);
					AimStrip(Strip);
					if (PaintSubStep == 0)
					{
						if (ProbeFrame == 3) Key(EKeys::LeftMouseButton, IE_Pressed);
						if (ProbeFrame >= 3)
						{
							const float P = Wall->GetStripProgress(Strip);
							const bool bStop = bPartialOnly ? (P >= 0.30f) : Wall->IsStripCovered(Strip);
							if (bStop)
							{
								Key(EKeys::LeftMouseButton, IE_Released);
								PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
								return true;
							}
						}
						if (Age - RenoStageAt > 8.0f) return Fail(TEXT("paint stage timeout"));
						return true;
					}
					// PC->InputKey queues events; wait for IE_Released to reach HandlePrimaryEnd.
					if (ProbeFrame < PaintSubStepFrame + 3) return true;
					const float P = Wall->GetStripProgress(Strip);
					if (P > 0.85f && bPartialOnly) return Fail(TEXT("partial strip overshot coverage"));
					const int32 ExpectedDone = (ProbeStage == 2) ? 1 : (ProbeStage == 3) ? 2 :
						(ProbeStage == 4 || ProbeStage == 5) ? (bPartialOnly ? 2 : 3) : (ProbeStage <= 6 ? 4 : ProbeStage == 7 ? 5 : 6);
					if (Wall->GetPaintedStripCount() != ExpectedDone) return Fail(TEXT("painted strip count mismatch"));
					const bool bShouldFull = (ProbeStage == 8);
					if (Wall->IsFullyPainted() != bShouldFull || Save->GetCompletedTargets().Contains(WallLabel) != bShouldFull)
						return Fail(TEXT("completion flag mismatch after painting"));
					if (Reno->GetHomeRemainingCount() != (PaintExpectedHome - (bShouldFull ? 1 : 0)))
						return Fail(TEXT("home remaining mismatch after painting"));
					if (bShouldFull && WeatheringVisible() != 0) return Fail(TEXT("weathering visible on finished wall"));
					if (bPartialOnly)
					{
						if (P < 0.25f || Wall->IsStripCovered(Strip)) return Fail(TEXT("partial progress not partial"));
						if (!Save->LoadFromDisk()) return Fail(TEXT("load disk after release failed"));
						const FLakesideSavedWallPaint* Rec = Save->FindWallPaintRecord(WallLabel);
						if (!Rec || Rec->StripProgress.Num() != 6 || Rec->StripCovered.Num() != 6 ||
							!Rec->StripCovered[0] || !Rec->StripCovered[1] || Rec->StripProgress[Strip] < 0.20f ||
							Rec->StripProgress[Strip] > 0.85f)
							return Fail(TEXT("release did not persist partial strip to disk"));
						if (Save->GetSelectedPaintIndex() != 3) return Fail(TEXT("selected paint index not persisted"));
					}
					UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA paint stage=%d strip=%d progress=%.4f done=%d"), ProbeStage, Strip, P, ExpectedDone);
					if (bPartialOnly) return RequestShot(TEXT("paint_01_partial_blue"));
					if (bShouldFull) return RequestShot(TEXT("paint_02_blue_done"));
					return NextStage();
				}
				if (ProbeStage == 9)
				{
					if (ProbeFrame == 2) Tap(EKeys::C);
					if (ProbeFrame < 8) return true;
					if (Pawn->GetCurrentPaintName().ToString() != TEXT("原木暖褐") || Save->GetSelectedPaintIndex() != 4)
						return Fail(TEXT("C press did not select warm brown"));
					return NextStage();
				}
				if (ProbeStage == 10)
				{
					AimStrip(0);
					if (PaintSubStep == 0)
					{
						if (ProbeFrame == 3) Key(EKeys::LeftMouseButton, IE_Pressed);
						if (ProbeFrame >= 4)
						{
							if (!Wall->IsFullyPainted()) return Fail(TEXT("recolor lost full painted state"));
							if (Wall->GetPaintedStripCount() != 6 || !Save->GetCompletedTargets().Contains(WallLabel))
								return Fail(TEXT("recolor dropped completed target"));
							if (Reno->GetHomeRemainingCount() != PaintExpectedHome - 1)
								return Fail(TEXT("recolor changed home remaining count"));
							if (WeatheringVisible() != 0) return Fail(TEXT("recolor brought back weathering"));
							const FLinearColor ExpectedColor = FMath::Lerp(LakeBlue, WarmBrown, Wall->GetStripProgress(0));
							if (ColorDist(Wall->GetStripVisualColor(0), ExpectedColor) > 0.03)
								return Fail(TEXT("strip visual color mismatch during recolor"));
							const FLinearColor Unpainted = Wall->UnpaintedColor;
							if (ColorDist(Wall->GetStripVisualColor(0), Unpainted) < 0.03f && Wall->GetStripProgress(0) < 0.5f)
								return Fail(TEXT("recolor flashed unpainted base color"));
							if (Wall->GetStripProgress(0) >= 0.30f)
							{
								Key(EKeys::LeftMouseButton, IE_Released);
								PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
								return true;
							}
						}
						if (Age - RenoStageAt > 8.0f) return Fail(TEXT("recolor timeout"));
						return true;
					}
					if (ProbeFrame < PaintSubStepFrame + 3) return true;
					const float P0 = Wall->GetStripProgress(0);
					if (P0 < 0.25f || P0 >= 0.95f) return Fail(TEXT("recolor strip progress out of partial range"));
					if (!Save->LoadFromDisk()) return Fail(TEXT("load disk after recolor release failed"));
					const FLakesideSavedWallPaint* Rec = Save->FindWallPaintRecord(WallLabel);
					if (!Rec || !Rec->StripProgress.IsValidIndex(0) || Rec->StripProgress[0] < 0.25f ||
						!Rec->StripTargetColors.IsValidIndex(0) || ColorDist(Rec->StripTargetColors[0], WarmBrown) > 0.02)
						return Fail(TEXT("recolor progress not persisted on release"));
					UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA recolored progress0=%.4f home=%d"), P0, Reno->GetHomeRemainingCount());
					return RequestShot(TEXT("paint_03_recolor_partial"));
				}
				if (ProbeStage == 11)
				{
					UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA complete resume=0 progress0=%.4f"), Wall->GetStripProgress(0));
					FPlatformMisc::RequestExit(false, TEXT("PaintPersistQA.Phase0"));
					return false;
				}
				return Fail(TEXT("unknown phase 0 stage"));
			}

			// Phase 1: fresh process resumed from the saved slot.
			if (ProbeStage == 0)
			{
				if (ProbeFrame == 1)
				{
					Pawn->SetActorLocation(FVector(-155, -155, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Tap(EKeys::Four);
				}
				AimStrip(2);
				if (Age - RenoStageAt < 0.4f || ProbeFrame < 8) return true;
				if (Pawn->IsOpeningIntroLocked() || !Save->HasLoadedSave()) return Fail(TEXT("loaded save replayed intro"));
				if (Save->GetSelectedPaintIndex() != 4 || Pawn->GetCurrentPaintName().ToString() != TEXT("原木暖褐"))
					return Fail(TEXT("selected paint color not restored on character"));
				if (!Wall->IsFullyPainted() || Wall->GetPaintedStripCount() != 6 || WeatheringVisible() != 0)
					return Fail(TEXT("wall not fully restored after restart"));
				if (Reno->GetHomeRemainingCount() != PaintExpectedHome - 1) return Fail(TEXT("home remaining not restored"));
				const float P0 = Wall->GetStripProgress(0);
				if (P0 <= 0.20f || P0 >= 0.90f || !Wall->IsStripCovered(0)) return Fail(TEXT("mid-recolor progress not restored"));
				if (ColorDist(Wall->GetStripVisualColor(0), FMath::Lerp(LakeBlue, WarmBrown, P0)) > 0.03)
					return Fail(TEXT("restored strip 0 color mismatch"));
				for (int32 i = 1; i < 6; ++i)
				{
					if (ColorDist(Wall->GetStripVisualColor(i), LakeBlue) > 0.03)
						return Fail(TEXT("restored other strip not lake blue"));
				}
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA restored progress0=%.4f home=%d paint=%s"),
					P0, Reno->GetHomeRemainingCount(), *Pawn->GetCurrentPaintName().ToString());
				return RequestShot(TEXT("paint_04_reload_restored"));
			}
			if (ProbeStage == 1)
			{
				AimStrip(0);
				if (PaintSubStep == 0)
				{
					if (ProbeFrame == 3) Key(EKeys::LeftMouseButton, IE_Pressed);
					if (ProbeFrame >= 4 && Wall->GetStripProgress(0) >= 1.0f)
					{
						Key(EKeys::LeftMouseButton, IE_Released);
						PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
						return true;
					}
					if (Age - RenoStageAt > 8.0f) return Fail(TEXT("finishing restored strip timeout"));
					return true;
				}
				if (ProbeFrame < PaintSubStepFrame + 3) return true;
				if (!Wall->IsFullyPainted() || !Wall->IsStripCovered(0)) return Fail(TEXT("finishing restored strip lost completion"));
				if (ColorDist(Wall->GetStripVisualColor(0), WarmBrown) > 0.02) return Fail(TEXT("strip 0 not full warm brown"));
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA finished restored strip 0 progress=%.4f"), Wall->GetStripProgress(0));
				return RequestShot(TEXT("paint_05_reload_recolor_done"));
			}
			if (ProbeStage == 2)
			{
				// Switching tool away mid-recolor must flush pending wall paint too.
				AimStrip(4);
				if (ProbeFrame == 3) { Tap(EKeys::C); Key(EKeys::LeftMouseButton, IE_Pressed); }
				if (PaintSubStep == 0 && ProbeFrame >= 8)
				{
					Tap(EKeys::One);
					PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
					return true;
				}
				if (PaintSubStep == 1 && ProbeFrame >= PaintSubStepFrame + 3)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Hand) return Fail(TEXT("key 1 did not switch to hand"));
					const FLakesideSavedWallPaint* Rec = Save->FindWallPaintRecord(WallLabel);
					if (!Rec || !Rec->StripTargetColors.IsValidIndex(4) || ColorDist(Rec->StripTargetColors[4], WarmWhite) > 0.02 ||
						!Rec->StripProgress.IsValidIndex(4) || Rec->StripProgress[4] <= 0.0f || Rec->StripProgress[4] >= 1.0f)
						return Fail(TEXT("tool switch did not flush partial recolor"));
					UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA tool-switch flush progress4=%.4f"), Rec->StripProgress[4]);
					Tap(EKeys::Four);
					return NextStage();
				}
				return true;
			}
			if (ProbeStage == 3)
			{
				// Debounce timer must persist to disk even while LMB is still held (aimed away).
				if (PaintSubStep == 0)
				{
					if (ProbeFrame == 2) Tap(EKeys::C);
					AimStrip(3);
					if (ProbeFrame == 6) Key(EKeys::LeftMouseButton, IE_Pressed);
					if (ProbeFrame >= 8 && Wall->GetStripProgress(3) >= 0.06f)
					{
						PC->SetControlRotation(((Wall->GetActorLocation() + FVector(0.0f, 0.0f, 800.0f)) - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
						PaintSubStep = 1; PaintSubStepFrame = ProbeFrame;
						return true;
					}
					if (Age - RenoStageAt > 8.0f) return Fail(TEXT("debounce prep paint timeout"));
					return true;
				}
				const FVector AwayPoint = Wall->GetActorLocation() + FVector(0.0f, 0.0f, 800.0f);
				PC->SetControlRotation((AwayPoint - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (PaintSubStep == 1)
				{
					// Allow camera manager to apply the new rotation before recording baseline.
					if (ProbeFrame < PaintSubStepFrame + 4) return true;
					TurnStart = Wall->GetStripProgress(3);
					RenoStageAt = Age;
					PaintSubStep = 2;
					return true;
				}
				if (Age - RenoStageAt < 0.9f) return true;
				if (FMath::Abs(Wall->GetStripProgress(3) - TurnStart) > 0.01f)
					return Fail(TEXT("strip kept painting while aimed away"));
				if (!Save->LoadFromDisk()) return Fail(TEXT("load disk after debounce failed"));
				const FLakesideSavedWallPaint* Rec = Save->FindWallPaintRecord(WallLabel);
				const FLinearColor MistGrey = Reno->GetPaintSwatches().IsValidIndex(1) ? Reno->GetPaintSwatches()[1].Color : FLinearColor::Gray;
				if (!Rec || Rec->StripProgress.Num() != 6 || !Rec->StripTargetColors.IsValidIndex(3) ||
					ColorDist(Rec->StripTargetColors[3], MistGrey) > 0.02 ||
					Rec->StripProgress[3] < 0.02f || Rec->StripProgress[3] > 0.98f)
					return Fail(TEXT("debounce timer did not persist to disk without release"));
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA debounce saved without release progress3=%.4f"), Rec->StripProgress[3]);
				Key(EKeys::LeftMouseButton, IE_Released);
				return NextStage();
			}
			if (ProbeStage == 4)
			{
				Wall->ResetWallState();
				Reno->PersistCompletedTargets();
				if (Wall->IsFullyPainted() || Wall->GetPaintedStripCount() != 0 || WeatheringVisible() != 6)
					return Fail(TEXT("reset did not restore unpainted wall and weathering"));
				if (Save->GetCompletedTargets().Contains(WallLabel) || Save->FindWallPaintRecord(WallLabel) != nullptr)
					return Fail(TEXT("reset did not clear saved wall record"));
				if (!Save->LoadFromDisk()) return Fail(TEXT("load disk after reset failed"));
				if (Save->GetCompletedTargets().Contains(WallLabel) || Save->FindWallPaintRecord(WallLabel) != nullptr)
					return Fail(TEXT("reset state not on disk"));
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA reset persisted cleanly"));
				return NextStage();
			}
			if (ProbeStage == 5)
			{
				// Legacy save with only CompletedTargets label and no wall paint record.
				Save->SyncWallPaintRecords(TArray<FLakesideSavedWallPaint>(), false);
				TArray<FName> Labels = Save->GetCompletedTargets();
				if (!Labels.Contains(WallLabel)) Labels.Add(WallLabel);
				Save->SetCompletedTargets(Labels, false);
				if (!Save->SaveToDisk()) return Fail(TEXT("legacy seed save failed"));
				Wall->ResetWallState();
				Reno->RegisterPaintWall(Wall);
				const FLinearColor LegacySage = Reno->GetPaintSwatches().IsValidIndex(2) ? Reno->GetPaintSwatches()[2].Color : FLinearColor::Green;
				if (!Wall->IsFullyPainted() || Wall->GetPaintedStripCount() != 6 || WeatheringVisible() != 0 ||
					ColorDist(Wall->GetStripVisualColor(0), LegacySage) > 0.02)
					return Fail(TEXT("legacy completed-label fallback did not paint sage green"));
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA legacy completed label restored sage green"));
				return NextStage();
			}
			if (ProbeStage == 6)
			{
				UE_LOG(LogLakeside, Display, TEXT("PaintPersistQA complete resume=1 home=%d"), Reno->GetHomeRemainingCount());
				FPlatformMisc::RequestExit(false, TEXT("PaintPersistQA.Phase1"));
				return false;
			}
			return Fail(TEXT("unknown phase 1 stage"));
		}

		bool TickHomeFlowShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (bHomeWalkShot) return TickHomeWalkShot(PC,Pawn);
			if (bHomeFinish) return TickHomeFinish(PC,Pawn);
			auto* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			ALakesideTrashActor* Trash = nullptr;
			ALakesideTrashBinActor* Bin = nullptr;
			ALakesideCarryItemActor* Carry = nullptr;
			ALakesideInstallSlotActor* Slot = nullptr;
			ALakesidePaintWallActor* Wall = nullptr;
			for (TActorIterator<ALakesideTrashActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_Trash_Box1"))) Trash = *It;
			for (TActorIterator<ALakesideTrashBinActor> It(World); It; ++It) Bin = *It;
			for (TActorIterator<ALakesideCarryItemActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_Carry_Firewood"))) Carry = *It;
			for (TActorIterator<ALakesideInstallSlotActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_CarrySlot_Firewood"))) Slot = *It;
			for (TActorIterator<ALakesidePaintWallActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_PaintWall_Living"))) Wall = *It;
			auto Fail = [&](const TCHAR* Why) {
				UE_LOG(LogLakeside, Error, TEXT("HomeFlowQA failed stage=%d why=%s prompt=%s loc=%s"), ProbeStage, Why,
					*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString(), *Pawn->GetActorLocation().ToString());
				FPlatformMisc::RequestExit(false, TEXT("HomeFlowQA.Failed")); return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Trash || !Bin || !Carry || !Slot || !Wall) return Fail(TEXT("missing actors"));
			auto Key = [PC](FKey K, EInputEvent E) {
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, E, FPlatformTime::Cycles64()));
			};
			auto Tap = [&](FKey K) { Held = K; Key(K, IE_Pressed); };
			auto Stand = [&](FVector P) { Pawn->SetActorLocation(P, false, nullptr, ETeleportType::TeleportPhysics); };
			auto Face = [&](FVector P) { PC->SetControlRotation((P - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation()); };
			const bool bPaint = ProbeStage == 5 || (ProbeStage >= 10 && ProbeStage <= 14) || ProbeStage == 16;
			if (ProbeFrame++ == 0)
			{
				RenoStageAt = Age;
				if (!Save->HasLoadedSave() || Commission->GetState() != ELakesideCommissionState::Delivered ||
					Save->GetBalance() != 1120 || Save->GetToolLevel() != 2 || !Save->IsBeaconLit() || Reno->GetShedRemainingCount() != 0)
					return Fail(TEXT("delivered save fixture mismatch"));
				if (ProbeStage == 0) { Stand(FVector(-180,-160,124)); Face(Trash->GetComponentsBoundingBox(true).GetCenter()); }
				if (ProbeStage == 3) { Stand(FVector(-180,-160,124)); Face(Trash->GetComponentsBoundingBox(true).GetCenter()); }
				if (ProbeStage == 4) { Stand(FVector(-215,95,124)); Face(Bin->GetDropTargetLocation()); }
				if (ProbeStage == 6) { Stand(FVector(20,147,124)); Face(Carry->GetActorLocation()+FVector(0,0,25)); }
				if (ProbeStage == 9) { Stand(FVector(-22,-390,124)); Face(Slot->GetActorLocation()); }
				if (bPaint)
				{
					Stand(FVector(-155,-155,124));
					const int32 Strip = ProbeStage == 5 || ProbeStage == 16 ? 0 : ProbeStage - 9;
					const float Y = -Wall->WallDimensions.Y*.5f+(Strip+.5f)*Wall->WallDimensions.Y/Wall->GetTotalStripCount();
					Face(Wall->GetActorTransform().TransformPosition(FVector(0,Y,112)));
				}
			}
			if (bHomeResume)
			{
				if (Age-RenoStageAt < 1.f) return true;
				if (Reno->GetHomeRemainingCount()!=8 || !Trash->IsCleared() || !Carry->IsInstalled() || !Slot->IsOccupied() || !Wall->IsFullyPainted() ||
					Pawn->GetHeldTrash() || Pawn->GetCarriedItem() || Save->GetCompletedTargets().Num()!=5) return Fail(TEXT("restart progress"));
				if (!bRequestedShot) { FScreenshotRequest::RequestScreenshot(FString(TEXT("home_19_restart")),true,false); bRequestedShot=true; return true; }
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("HomeFlowQA resume complete home=8 completed=5 balance=1120"));
				FPlatformMisc::RequestExit(false,TEXT("HomeFlowQA.ResumeDone")); return false;
			}
			if (ProbeFrame == 12)
			{
				if (ProbeStage==1 || ProbeStage==3 || ProbeStage==4 || ProbeStage==6 || ProbeStage==9) Tap(EKeys::E);
				if (ProbeStage==2) Tap(EKeys::Two);
				if (ProbeStage==5 || ProbeStage==10) Tap(EKeys::Four);
				if (ProbeStage==7) Tap(EKeys::M);
				if (ProbeStage==8 || ProbeStage==18) Tap(EKeys::Escape);
				if (ProbeStage==16) Tap(EKeys::C);
				if (ProbeStage==17) Tap(EKeys::M);
			}
			// After closing the phone, change tools while carrying, then pick up again.
			// The same unobstructed floor position is covered by CarryQA safe-drop checks.
			if (ProbeStage==8 && ProbeFrame==24) PC->SetControlRotation(FRotator(10,90,0));
			if (ProbeStage==8 && ProbeFrame==25) Tap(EKeys::Four);
			if (ProbeStage==8 && ProbeFrame==35)
			{
				if (Carry->IsCarried() || Pawn->GetCarriedItem() || Carry->IsInstalled() || Pawn->GetCurrentTool()!=ELakesideTool::Roller)
					return Fail(TEXT("carry tool switch did not safely drop"));
				if (!FMath::IsNearlyEqual(Carry->GetActorLocation().Z,36.,1.)) return Fail(TEXT("carry drop floor"));
				UE_LOG(LogLakeside,Display,TEXT("HomeFlowQA carry tool switch safe drop tool=4 home=%d"),Reno->GetHomeRemainingCount());
				Face(Carry->GetActorLocation()+FVector(0,0,25));
			}
			if (ProbeStage==8 && ProbeFrame==50) Tap(EKeys::E);
			if (ProbeFrame==25 && bPaint) Key(EKeys::LeftMouseButton, IE_Pressed);
			if ((ProbeStage==7 || ProbeStage==17) && ProbeFrame==25) Tap(EKeys::Tab);
			if (Age-RenoStageAt < 1.5f || ProbeFrame < (ProbeStage==8 ? 60 : 35)) return true;
			if (bPaint) Key(EKeys::LeftMouseButton, IE_Released);
			const int32 ExpectedHome = ProbeStage<4 ? 11 : ProbeStage<9 ? 10 : ProbeStage<14 ? 9 : 8;
			if (Reno->GetHomeRemainingCount()!=ExpectedHome) return Fail(TEXT("home counter changed incorrectly"));
			if ((ProbeStage==1 || ProbeStage==3) && (Pawn->GetHeldTrash()!=Trash || Pawn->GetCurrentTool()!=ELakesideTool::Hand)) return Fail(TEXT("pickup"));
			if (ProbeStage==2 && (Pawn->GetHeldTrash() || Trash->IsCleared() || Pawn->GetCurrentTool()!=ELakesideTool::Mop)) return Fail(TEXT("tool switch dropped trash"));
			if (ProbeStage>=4 && (!Trash->IsCleared() || Pawn->GetHeldTrash())) return Fail(TEXT("deposit"));
			if (ProbeStage>=6 && ProbeStage<=8 && (Pawn->GetCarriedItem()!=Carry || !Carry->IsCarried())) return Fail(TEXT("carry lost"));
			if (ProbeStage>=9 && (!Carry->IsInstalled() || !Slot->IsOccupied() || Pawn->GetCarriedItem())) return Fail(TEXT("install"));
			const int32 ExpectedStrips = ProbeStage<5 ? 0 : ProbeStage<10 ? 1 : ProbeStage<15 ? ProbeStage-8 : 6;
			if (Wall->GetPaintedStripCount()!=ExpectedStrips) return Fail(TEXT("paint progress lost across activities"));
			if ((ProbeStage==7 || ProbeStage==17) && (!HUD->IsDeviceOpen() || HUD->GetPhoneTabIndex()!=1 || HUD->IsShowingShedList() || HUD->IsContextPromptVisible() || HUD->IsToolPromptVisible())) return Fail(TEXT("phone list or visibility"));
			if ((ProbeStage==8 || ProbeStage==18) && HUD->IsDeviceOpen()) return Fail(TEXT("phone close"));
			const FString ExpectedAction=FString::Printf(TEXT("工钱已到账，小屋还有 %d 件家务可做"),ExpectedHome);
			if (HUD->GetCommissionNextAction()!=ExpectedAction) return Fail(TEXT("next action"));
			if (!HUD->IsDeviceOpen())
			{
				const bool bTrashHint = WidgetTreeHasText(HUD->GetRootWidget(), TEXT("对准餐桌旁的废料筐按 E 放入"));
				const bool bCarryHint = WidgetTreeHasText(HUD->GetRootWidget(), TEXT("对准壁炉右侧标记按 E 安放"));
				if (bTrashHint != (Pawn->GetHeldTrash()!=nullptr) || bCarryHint != (Pawn->GetCarriedItem()!=nullptr))
					return Fail(TEXT("stale or missing held-item guidance"));
				const FString Summary=FString::Printf(TEXT("已完成 %d 件，还剩 %d 件"),11-ExpectedHome,ExpectedHome);
				if (!WidgetTreeHasText(HUD->GetRootWidget(),Summary) || !WidgetTreeHasText(HUD->GetRootWidget(),ExpectedAction))
					return Fail(TEXT("rendered tracker count or action"));
			}
			if (!bRequestedShot && (ProbeStage==1 || ProbeStage==6 || ProbeStage==8 || ProbeStage==15 || ProbeStage==17))
			{
				FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("home_%02d"),ProbeStage),true,false); bRequestedShot=true; return true;
			}
			if (FScreenshotRequest::IsScreenshotRequested()) return true;
			UE_LOG(LogLakeside, Display,TEXT("HomeFlowQA stage=%d home=%d strips=%d held=%d carried=%d prompt=%s"),ProbeStage,ExpectedHome,ExpectedStrips,
				Pawn->GetHeldTrash()!=nullptr,Pawn->GetCarriedItem()!=nullptr,*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
			if (ProbeStage==18)
			{
				if (Save->GetCompletedTargets().Num()!=5) return Fail(TEXT("completed IDs"));
				UE_LOG(LogLakeside,Display,TEXT("HomeFlowQA complete home=8 completed=5 balance=1120"));
				FPlatformMisc::RequestExit(false,TEXT("HomeFlowQA.Done")); return false;
			}
			++ProbeStage; ProbeFrame=0; bRequestedShot=false; return true;
		}

		bool TickOrderFlowShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World->GetSubsystem<ULakesideSaveGameSubsystem>();
			auto* Reno = World->GetSubsystem<ULakesideRenovationSubsystem>();
			auto* Commission = World->GetSubsystem<ULakesideCommissionSubsystem>();
			auto* Place = Pawn->GetPlacementComponent();
			auto Key = [PC](FKey K, EInputEvent E)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, E, FPlatformTime::Cycles64()));
			};
			auto Tap = [&](FKey K) { Held = K; Key(K, IE_Pressed); };
			auto Fail = [&](const TCHAR* Why) -> bool
			{
				UE_LOG(LogLakeside, Error, TEXT("OrderFlowQA failed phase=%d stage=%d sub=%d why=%s loc=%s"),
					OrderPhase, ProbeStage, FlowSub, Why, *Pawn->GetActorLocation().ToString());
				FPlatformMisc::RequestExit(false, TEXT("OrderFlowQA.Failed"));
				return false;
			};
			if (!HUD || !Save || !Reno || !Commission || !Place) return Fail(TEXT("missing subsystem or hud"));
			++ProbeFrame;
			const FVector Loc = Pawn->GetActorLocation();
			if (bFlowPrevLocSet)
			{
				const float StepCm = FVector::Dist2D(Loc, FlowPrevFrameLoc);
				if (StepCm < 50.f) { FlowTotalWalkCm += StepCm; if (ProbeStage == 4 || ProbeStage == 8) FlowWalkLegCm += StepCm; }
			}
			FlowPrevFrameLoc = Loc; bFlowPrevLocSet = true;
			if (Loc.X < -430.f) FlowMinOutdoorZ = FMath::Min(FlowMinOutdoorZ, static_cast<float>(Loc.Z));
			auto ReleaseSprint = [&]()
			{
				if (bFlowSprintDown)
				{
					Key(EKeys::LeftShift, IE_Released);
					bFlowSprintDown = false;
				}
			};
			auto NextStage = [&]()
			{
				ReleaseSprint();
				++ProbeStage; ProbeFrame = 0; FlowSub = 0; FlowStageAt = Age; FlowSubAt = Age; FlowActionAt = Age;
				bFlowWalkInit = false; WalkPts.Reset(); bRequestedShot = false;
				bFlowMidShot = false; bFlowHaveCandidate = false; FlowStandIdx = 0;
			};
			auto NextSub = [&]()
			{
				++FlowSub; FlowSubAt = Age; FlowActionAt = Age; bFlowWalkInit = false; WalkPts.Reset();
			};
			auto ShotReady = [&](const TCHAR* Name) -> bool
			{
				if (!bRequestedShot)
				{
					FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
					bRequestedShot = true;
					return false;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return false;
				bRequestedShot = false;
				return true;
			};
			auto FacePoint = [&](const FVector& Pt)
			{
				PC->SetControlRotation((Pt - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			};
			auto StraightWalk = [&](const FVector& Target, float Tolerance) -> bool
			{
				const float D = FVector::Dist2D(Loc, Target);
				if (D <= Tolerance) return true;
				const FVector Dir = FVector(Target.X - Loc.X, Target.Y - Loc.Y, 0.f).GetSafeNormal();
				PC->SetControlRotation(FRotator(0.f, Dir.Rotation().Yaw, 0.f));
				Pawn->AddMovementInput(Dir, 1.f);
				return false;
			};
			auto FindDoorNear = [&](const FVector& Approx) -> ALakesideDoorActor*
			{
				ALakesideDoorActor* BestD = nullptr; float BestD2 = 1e12f;
				for (TActorIterator<ALakesideDoorActor> It(World); It; ++It)
				{
					const float D2 = FVector::Dist2D(It->GetActorLocation(), Approx);
					if (D2 < BestD2) { BestD2 = D2; BestD = *It; }
				}
				return BestD2 < 120.f ? BestD : nullptr;
			};
			auto BeaconOn = [&](bool bExpect) -> bool
			{
				bool bFoundGlow = false, bFoundLamp = false, bGlowOk = false, bLampOk = false;
				for (TActorIterator<AActor> It(World); It; ++It)
				{
					const FString Label = It->GetActorNameOrLabel();
					if (Label == TEXT("Shed_WindowGlow") || It->GetName().StartsWith(TEXT("Shed_WindowGlow")))
					{
						bFoundGlow = true; bGlowOk = (It->IsHidden() != bExpect);
					}
					else if (Label == TEXT("ShedLight_Main") || It->GetName().StartsWith(TEXT("ShedLight_Main")))
					{
						if (UPointLightComponent* Lamp = It->FindComponentByClass<UPointLightComponent>())
						{
							bFoundLamp = true;
							bLampOk = bExpect ? (Lamp->IsVisible() && Lamp->Intensity > 0.1f) : (!Lamp->IsVisible() || Lamp->Intensity < 0.1f);
						}
					}
				}
				UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA beacon expect=%d glow=%d ok=%d lamp=%d ok=%d"), bExpect, bFoundGlow, bGlowOk, bFoundLamp, bLampOk);
				return bFoundGlow && bFoundLamp && bGlowOk && bLampOk;
			};
			// Answer the delayed arrival call through M so it never blocks phone keys later.
			if (OrderPhase == 0 && HUD->IsArrivalCallRinging() && !HUD->IsDeviceOpen() && Age - FlowLastAnswerTry > 1.5f)
			{
				Tap(EKeys::M); FlowLastAnswerTry = Age;
			}

			if (OrderPhase == 1)
			{
				if (ProbeStage == 0)
				{
					if (!Save->HasLoadedSave() || HUD->IsOpeningIntroVisible() || Pawn->IsOpeningIntroLocked()) return Fail(TEXT("phase1 save or intro state"));
					if (Commission->GetState() != ELakesideCommissionState::Delivered || Save->GetBalance() != FlowExpectedBalance ||
						Save->GetToolLevel() != 2 || !Save->IsBeaconLit() || Reno->GetShedRemainingCount() != 0 ||
						Place->GetPlacedCount() != 1 || Save->GetFurnitureRecords().Num() != 1 || Save->GetCompletedTargets().Num() < 2)
						return Fail(TEXT("phase1 persisted state mismatch"));
					if (!BeaconOn(true)) return Fail(TEXT("phase1 beacon lights not restored"));
					PC->SetControlRotation(FRotator(-4.f, 15.f, 0.f));
					UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA phase1 resume verified balance=%d placed=%d loc=%s"), Save->GetBalance(), Place->GetPlacedCount(), *Loc.ToString());
					NextStage(); return true;
				}
				if (ProbeStage == 1)
				{
					// Real short walk after loading to prove movement is unlocked and the loaded HUD shows delivery.
					if (Age - FlowStageAt < 0.4f) return true;
					if (FlowSub == 0)
					{
						if (!StraightWalk(FVector(-880, -60, 0), 30.f)) { if (Age - FlowStageAt > 8.f) return Fail(TEXT("phase1 deck walk timeout")); return true; }
						if (FlowTotalWalkCm < 50.f) return Fail(TEXT("phase1 movement did not advance"));
						const FString ExpectedHint = FString::Printf(TEXT("工钱已到账，小屋还有 %d 件家务可做"), Reno->GetHomeRemainingCount());
						if (HUD->GetCommissionNextAction(false) != ExpectedHint) return Fail(TEXT("phase1 restored next action mismatch"));
						NextSub(); return true;
					}
					if (FlowSub == 1)
					{
						FacePoint(FVector(-300, -60, 80));
						if (Age - FlowSubAt < 0.6f) return true;
						if (!ShotReady(TEXT("flow_16_resume_loaded"))) return true;
						NextSub(); return true;
					}
					if (Age - FlowSubAt < 1.2f) return true;
					UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA phase1 complete balance=%d"), Save->GetBalance());
					FPlatformMisc::RequestExit(false, TEXT("OrderFlowQA.Phase1Done"));
					return false;
				}
				return Fail(TEXT("phase1 invalid stage"));
			}

			switch (ProbeStage)
			{
			case 0:
			{
				if (ProbeFrame == 2)
				{
					Save->ResetSaveData(); Reno->ResetAllForPreview();
					Pawn->SetCurrentTool(ELakesideTool::Hand);
					// Pick a capsule-clear standing spot in front of the study desk, not inside chair collision.
					const FVector DeskStands[6] = {
						FVector(205, -55, 124), FVector(195, -60, 124), FVector(200, 110, 124),
						FVector(180, -40, 124), FVector(180, 60, 124), FVector(215, -80, 124)};
					bool bFoundStand = false;
					FVector StandLoc = DeskStands[0];
					for (const FVector& Cand : DeskStands)
					{
						float GZ = 0.f;
						if (FlowGroundAt(World, Pawn, Cand.X, Cand.Y, 0, GZ) && FlowCapsuleFree(World, Pawn, Cand.X, Cand.Y, GZ))
						{ StandLoc = Cand; bFoundStand = true; break; }
					}
					UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA study stand free=%d loc=%s"), bFoundStand, *StandLoc.ToString());
					Pawn->SetActorLocation(StandLoc, false, nullptr, ETeleportType::TeleportPhysics);
					PC->SetControlRotation((FVector(342, 42, 110) - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
					bFlowPrevLocSet = false; FlowMinOutdoorZ = 9999.f;
					for (TActorIterator<ALakesideDirtActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_Dirt_Shed"))) FlowDirt = *It;
					for (TActorIterator<ALakesideRepairSpotActor> It(World); It; ++It) if (It->ActorHasTag(TEXT("M2_Repair_Shed"))) FlowSpot = *It;
					FlowStudyDoor = FindDoorNear(FVector(60, 0, 37));
					FlowFrontDoor = FindDoorNear(FVector(-410, -120, 37));
					FlowStageAt = Age; FlowSubAt = Age; FlowActionAt = Age;
				}
				if (!FlowDirt.IsValid() || !FlowSpot.IsValid() || !FlowStudyDoor.IsValid() || !FlowFrontDoor.IsValid())
				{ if (Age - FlowStageAt > 12.f) return Fail(TEXT("missing shed or door fixtures")); return true; }
				if (Age - FlowStageAt < 1.2f) return true;
				if (Commission->GetState() != ELakesideCommissionState::NotAccepted || Save->GetBalance() != 160 ||
					Reno->GetShedRemainingCount() != 2 || Reno->GetHomeRemainingCount() != 11) return Fail(TEXT("stage0 initial values"));
				if (HUD->GetCommissionNextAction(false) != TEXT("去书房电脑看老顾的委托邮件")) return Fail(TEXT("stage0 guide text"));
				if (!BeaconOn(false)) return Fail(TEXT("stage0 beacon should be off"));
				if (!ShotReady(TEXT("flow_00_study_ready"))) return true;
				NextStage(); return true;
			}
			case 1:
			{
				if (FlowSub == 0)
				{
					if (ProbeFrame == 3) Tap(EKeys::F);
					if (HUD->IsDesktopOpen())
					{
						if (HUD->GetOsPageIndex() != 0) return Fail(TEXT("computer did not open on mail"));
						NextSub(); return true;
					}
					if (Age - FlowSubAt > 4.f) return Fail(TEXT("F open computer timeout"));
					return true;
				}
				if (FlowSub == 1)
				{
					if (Age - FlowSubAt < 0.2f) return true;
					if (Commission->GetState() != ELakesideCommissionState::Accepted)
					{
						Tap(EKeys::Enter); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("Enter accept commission failed"));
						return true;
					}
					if (Save->GetBalance() != 160 || HUD->GetCommissionNextAction(true) != TEXT("去湖边栈桥收拾棚屋，还剩 2 件"))
						return Fail(TEXT("accepted next action or balance"));
					if (!ShotReady(TEXT("flow_01_mail_accepted"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 2)
				{
					if (HUD->IsDesktopOpen())
					{
						if (Age - FlowActionAt < 0.2f) return true;
						Tap(EKeys::F); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("F close computer timeout"));
						return true;
					}
					if (PC->bShowMouseCursor || PC->IsMoveInputIgnored()) return Fail(TEXT("input not restored after closing computer"));
					NextStage(); return true;
				}
				return Fail(TEXT("stage1 sub"));
			}
			case 2:
			{
				if (FlowSub == 0)
				{
					if (Age - FlowSubAt < 0.15f) return true;
					if (!HUD->IsDeviceOpen())
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::M); FlowActionAt = Age; }
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("M open phone timeout"));
						return true;
					}
					if (HUD->IsDesktopOpen()) return Fail(TEXT("phone opened desktop"));
					if (HUD->GetPhoneTabIndex() != 1)
					{
						if (Age - FlowActionAt >= 0.3f) { Tap(EKeys::Tab); FlowActionAt = Age; }
						if (Age - FlowSubAt > 5.f) return Fail(TEXT("Tab phone tasks timeout"));
						return true;
					}
					if (!HUD->IsShowingShedList()) return Fail(TEXT("phone did not default to active shed list at home"));
					if (!ShotReady(TEXT("flow_02_phone_shed_at_home"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 1)
				{
					if (HUD->IsDeviceOpen())
					{
						if (Age - FlowActionAt < 0.2f) return true;
						Tap(EKeys::M); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("M close phone timeout"));
						return true;
					}
					// Tracker intentionally stays folded until the arrival call is answered or missed (bSentCoastNote).
					if (!HUD->IsQuestTrackerVisible())
					{
						if (Age - FlowSubAt > 65.f) return Fail(TEXT("quest tracker still folded after arrival call window"));
						return true;
					}
					if (!bFlowMidShot) { bFlowMidShot = true; PC->SetControlRotation(FRotator(0.f, 100.f, 0.f)); FlowActionAt = Age; return true; }
					if (Age - FlowActionAt < 0.5f) return true;
					if (!ShotReady(TEXT("flow_03_tracker_shed_at_home"))) return true;
					NextStage(); return true;
				}
				return Fail(TEXT("stage2 sub"));
			}
			case 3:
			{
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				if (FlowSub == 0) { const int32 R = WalkToward(PC, Pawn, FVector(130, 0, 36), Indoor, 20.f, 0, 20.f); if (R < 0) return Fail(TEXT("walk inside study door")); if (R == 1) NextSub(); return true; }
				if (FlowSub == 1)
				{
					if (FlowStudyDoor->IsOpen() && Age - FlowActionAt >= 1.1f) { NextSub(); return true; }
					FacePoint(FlowStudyDoor->GetComponentsBoundingBox(false).GetCenter());
					if (Pawn->GetInteractComponent()->GetFocusedActor() == FlowStudyDoor && Age - FlowActionAt >= 1.2f) { Tap(EKeys::E); FlowActionAt = Age; }
					if (Age - FlowSubAt > 8.f) return Fail(TEXT("study door did not open"));
					return true;
				}
				if (FlowSub == 2) { const int32 R = WalkToward(PC, Pawn, FVector(0, 0, 36), Indoor, 20.f, 0, 22.f); if (R < 0) return Fail(TEXT("walk through study door")); if (R == 1) NextSub(); return true; }
				if (FlowSub == 3) { const int32 R = WalkToward(PC, Pawn, FVector(-320, -120, 36), Indoor, 20.f, 0, 20.f); if (R < 0) return Fail(TEXT("walk inside front door")); if (R == 1) NextSub(); return true; }
				if (FlowSub == 4)
				{
					if (!FlowFrontDoor->IsOpen())
					{
						FacePoint(FlowFrontDoor->GetComponentsBoundingBox(false).GetCenter());
						if (Pawn->GetInteractComponent()->GetFocusedActor() == FlowFrontDoor && Age - FlowActionAt >= 1.2f) { Tap(EKeys::E); FlowActionAt = Age; }
						if (Age - FlowSubAt > 8.f) return Fail(TEXT("front door did not open"));
						return true;
					}
					if (Age - FlowActionAt < 1.0f) return true;
					FlowActionAt = Age; NextSub(); return true;
				}
				if (FlowSub == 5) { if (!StraightWalk(FVector(-520, -120, 0), 25.f)) { if (Age - FlowSubAt > 12.f) return Fail(TEXT("exit front doorway")); return true; } NextSub(); return true; }
				if (FlowSub == 6) { if (!StraightWalk(FVector(-720, -120, 0), 30.f)) { if (Age - FlowSubAt > 12.f) return Fail(TEXT("cross west deck")); return true; } NextSub(); return true; }
				if (FlowSub == 7)
				{
					if (!StraightWalk(FVector(-880, -80, 0), 35.f)) { if (Age - FlowSubAt > 12.f) return Fail(TEXT("down west steps")); return true; }
					if (Loc.X > -800.f) return Fail(TEXT("did not leave cottage"));
					FlowWalkLegCm = 0.f; FlowMinOutdoorZ = 9999.f; NextStage(); return true;
				}
				return Fail(TEXT("stage3 sub"));
			}
			case 4:
			{
				const FBox Outdoors(FVector(-3300, -400, 0), FVector(300, 6500, 500));
				FVector LegTargets[4] = { FVector(-800, 2200, 0), FVector(-700, 4600, 0), FVector(-2450, 5650, 0), FVector(-2600, 5870, 0) };
				if (!bFlowMidShot && Loc.Y > 1700.f && Loc.Y < 4200.f)
				{
					bFlowMidShot = true;
					FScreenshotRequest::RequestScreenshot(TEXT("flow_05_lakeshore_walk"), true, false);
				}
				if (FlowSub < 4)
				{
					const int32 R = WalkToward(PC, Pawn, LegTargets[FlowSub], Outdoors, 80.f, 1, FlowSub == 3 ? 45.f : 65.f, true);
					if (R < 0) return Fail(TEXT("outdoor walk leg to shed"));
					if (R == 1) NextSub();
					return true;
				}
				ReleaseSprint();
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				if (FlowWalkLegCm < 5500.f) return Fail(TEXT("outdoor walk distance too short to be real hiking"));
				if (FlowMinOutdoorZ < -20.f) return Fail(TEXT("character dipped below dry shoreline during hike"));
				FacePoint(FVector(-2600, 5985, 110));
				if (Age - FlowSubAt < 0.8f) return true;
				if (HUD->GetCommissionNextAction(false) != TEXT("去湖边栈桥收拾棚屋，还剩 2 件")) return Fail(TEXT("guide at shed arrival"));
				if (!ShotReady(TEXT("flow_06_shed_arrival_hud"))) return true;
				UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA arrived shed walkCm=%.0f minZ=%.1f age=%.1f callAnswered=%d"), FlowWalkLegCm, FlowMinOutdoorZ, Age, !HUD->IsArrivalCallRinging());
				NextStage(); return true;
			}
			case 5:
			{
				if (FlowSub == 0)
				{
					if (Age - FlowSubAt < 0.2f) return true;
					if (!HUD->IsDeviceOpen())
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::M); FlowActionAt = Age; }
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("M open phone at shed"));
						return true;
					}
					if (HUD->GetPhoneTabIndex() != 1)
					{
						if (Age - FlowActionAt >= 0.3f) { Tap(EKeys::Tab); FlowActionAt = Age; }
						if (Age - FlowSubAt > 5.f) return Fail(TEXT("Tab phone at shed"));
						return true;
					}
					if (!HUD->IsShowingShedList()) return Fail(TEXT("shed phone list not shed"));
					if (!ShotReady(TEXT("flow_07_phone_shed_at_shed"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 1)
				{
					if (HUD->IsDeviceOpen())
					{
						if (Age - FlowActionAt < 0.2f) return true;
						Tap(EKeys::M); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("close phone at shed"));
						return true;
					}
					NextStage(); return true;
				}
				return Fail(TEXT("stage5 sub"));
			}
			case 6:
			{
				auto* Dirt = FlowDirt.Get();
				if (!Dirt) return Fail(TEXT("dirt actor invalid"));
				const FBox ShedApron(FVector(-2840, 5880, 0), FVector(-2360, 6410, 400));
				if (FlowSub == 0)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Mop)
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::Two); FlowActionAt = Age; }
						if (Age - FlowSubAt > 3.f) return Fail(TEXT("key 2 did not equip mop"));
						return true;
					}
					FlowActionAt = Age; NextSub(); return true;
				}
				if (FlowSub == 1) { const int32 R = WalkToward(PC, Pawn, FVector(-2690, 6190, 36), ShedApron, 20.f, 3, 20.f); if (R < 0) return Fail(TEXT("walk to dirt stand")); if (R == 1) { FlowActionAt = Age; NextSub(); } return true; }
				if (FlowSub == 2)
				{
					FacePoint(Dirt->GetActorLocation());
					if (Age - FlowSubAt < 0.25f) return true;
					if (!bFlowHaveCandidate)
					{
						Key(EKeys::LeftMouseButton, IE_Pressed); bFlowHaveCandidate = true; FlowActionAt = Age;
					}
					if (Dirt->GetCleanProgress() > 0.35f && Dirt->GetCleanProgress() < 0.85f && !bFlowMidShot)
					{
						bFlowMidShot = true;
						FScreenshotRequest::RequestScreenshot(TEXT("flow_08_scrubbing_shed"), true, false);
					}
					if (Dirt->GetCleanProgress() <= 0.f && Age - FlowActionAt > 2.5f) return Fail(TEXT("mop scrub made no progress"));
					if (!Dirt->IsCleaned()) { if (Age - FlowSubAt > 10.f) return Fail(TEXT("dirt not cleaned")); return true; }
					Key(EKeys::LeftMouseButton, IE_Released);
					bFlowHaveCandidate = false; FlowActionAt = Age;
					if (Reno->GetShedRemainingCount() != 1) return Fail(TEXT("shed remaining after cleaning"));
					NextSub(); return true;
				}
				if (Age - FlowActionAt < 0.4f || FScreenshotRequest::IsScreenshotRequested()) return true;
				NextStage(); return true;
			}
			case 7:
			{
				auto* Spot = FlowSpot.Get();
				if (!Spot) return Fail(TEXT("repair spot invalid"));
				const FBox ShedApron(FVector(-2840, 5880, 0), FVector(-2360, 6410, 400));
				if (FlowSub == 0)
				{
					const int32 R = WalkToward(PC, Pawn, FVector(-2565, 6215, 36), ShedApron, 20.f, 3, 20.f);
					if (R < 0) return Fail(TEXT("walk to repair stand"));
					if (R == 1) { Tap(EKeys::Three); FlowActionAt = Age; NextSub(); }
					return true;
				}
				if (FlowSub == 1)
				{
					if (Pawn->GetCurrentTool() != ELakesideTool::Hammer)
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::Three); FlowActionAt = Age; }
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("key 3 did not equip hammer"));
						return true;
					}
					FacePoint(Spot->GetActorLocation() + FVector(0, 0, 5));
					if (Age - FlowSubAt < 0.25f) return true;
					if (Age - FlowActionAt >= 0.34f && !Spot->IsRepaired())
					{
						Tap(EKeys::LeftMouseButton); FlowActionAt = Age;
					}
					if (!Spot->IsRepaired()) { if (Age - FlowSubAt > 10.f) return Fail(TEXT("hammer clicks did not finish spot")); return true; }
					if (Reno->GetShedRemainingCount() != 0 || !Reno->AreShedErrandsDone()) return Fail(TEXT("shed errands not done after hammer"));
					FlowActionAt = Age; NextSub(); return true;
				}
				if (Age - FlowActionAt < 0.5f) return true;
				if (Pawn->GetCurrentTool() != ELakesideTool::Hand) { Tap(EKeys::One); if (Age - FlowSubAt > 4.f) return Fail(TEXT("key 1 hand tool")); return true; }
				FacePoint(FVector(-2600, 6060, 55));
				if (Age - FlowSubAt < 1.0f) return true;
				if (HUD->GetCommissionNextAction(false) != TEXT("棚屋已修好，回书房电脑交房领工钱")) return Fail(TEXT("post-shed next action"));
				if (!ShotReady(TEXT("flow_09_shed_done_next_action"))) return true;
				FlowWalkLegCm = 0.f; FlowMinOutdoorZ = 9999.f; NextStage(); return true;
			}
			case 8:
			{
				const FBox Outdoors(FVector(-3300, -400, 0), FVector(300, 6500, 500));
				const FBox ShedApron(FVector(-2840, 5880, 0), FVector(-2360, 6410, 400));
				if (FlowSub == 0) { ReleaseSprint(); const int32 R = WalkToward(PC, Pawn, FVector(-2600, 5910, 0), ShedApron, 20.f, 3, 25.f); if (R < 0) return Fail(TEXT("exit shed doorway")); if (R == 1) NextSub(); return true; }
				FVector LegTargets[4] = { FVector(-2450, 5650, 0), FVector(-700, 4600, 0), FVector(-800, 2200, 0), FVector(-880, -80, 0) };
				if (FlowSub < 5)
				{
					const int32 R = WalkToward(PC, Pawn, LegTargets[FlowSub - 1], Outdoors, 80.f, 1, FlowSub == 4 ? 45.f : 65.f, true);
					if (R < 0) return Fail(TEXT("return outdoor leg"));
					if (R == 1) NextSub();
					return true;
				}
				ReleaseSprint();
				if (FlowWalkLegCm < 5500.f) return Fail(TEXT("return walk distance too short"));
				if (FlowMinOutdoorZ < -20.f) return Fail(TEXT("return dipped into water"));
				FlowActionAt = Age; NextStage(); return true;
			}
			case 9:
			{
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				if (FlowSub == 0) { if (!StraightWalk(FVector(-720, -120, 0), 30.f)) { if (Age - FlowSubAt > 12.f) return Fail(TEXT("return up west steps")); return true; } NextSub(); return true; }
				if (FlowSub == 1) { if (!StraightWalk(FVector(-320, -120, 0), 22.f)) { if (Age - FlowSubAt > 15.f) return Fail(TEXT("return through front door")); return true; } NextSub(); return true; }
				if (FlowSub == 2)
				{
					if (!FlowFrontDoor->IsOpen()) { FacePoint(FlowFrontDoor->GetComponentsBoundingBox(false).GetCenter()); if (Age - FlowActionAt > 1.2f) { Tap(EKeys::E); FlowActionAt = Age; } if (Age - FlowSubAt > 6.f) return Fail(TEXT("front door closed on return")); return true; }
					if (HUD->GetCommissionNextAction(false) != TEXT("棚屋已修好，回书房电脑交房领工钱")) return Fail(TEXT("return guide text"));
					PC->SetControlRotation(FRotator(0.f, 0.f, 0.f));
					if (!ShotReady(TEXT("flow_10_back_at_cottage"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 3)
				{
					const int32 R = WalkToward(PC, Pawn, FVector(240, 20, 36), Indoor, 20.f, 0, 22.f);
					if (R < 0) return Fail(TEXT("walk back to study desk"));
					if (R == 1) NextSub(); return true;
				}
				if (FlowSub == 4)
				{
					FacePoint(FVector(342, 42, 120));
					if (Age - FlowSubAt < 0.6f) return true;
					NextStage(); return true;
				}
				return Fail(TEXT("stage9 sub"));
			}
			case 10:
			{
				if (FlowSub == 0)
				{
					if (!HUD->IsDesktopOpen())
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::F); FlowActionAt = Age; }
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("F open computer to deliver"));
						return true;
					}
					if (!HUD->IsDesktopOpen() || HUD->GetOsPageIndex() != 0) return Fail(TEXT("deliver desktop not mail page"));
					if (!ShotReady(TEXT("flow_11_mail_ready_deliver"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 1)
				{
					if (Age - FlowSubAt < 0.2f) return true;
					if (Commission->GetState() != ELakesideCommissionState::Delivered)
					{
						if (Age - FlowActionAt >= 0.5f) { Tap(EKeys::Enter); FlowActionAt = Age; }
						if (Age - FlowSubAt > 5.f) return Fail(TEXT("Enter deliver failed"));
						return true;
					}
					if (Save->GetBalance() != 1360 || Commission->GetLastBasePayout() != 1200 || Commission->GetLastBonusPayout() != 0 ||
						Save->GetToolLevel() != 2 || !Save->IsBeaconLit() || Reno->GetHomeRemainingCount() != 11)
						return Fail(TEXT("delivery payout upgrade or beacon state"));
					if (!BeaconOn(true)) return Fail(TEXT("beacon lights not on after delivery"));
					if (!ShotReady(TEXT("flow_12_mail_delivered"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 2)
				{
					if (HUD->GetOsPageIndex() != 2)
					{
						if (Age - FlowActionAt >= 0.3f) { Tap(EKeys::Tab); FlowActionAt = Age; }
						if (Age - FlowSubAt > 5.f) return Fail(TEXT("Tab to shop timeout"));
						return true;
					}
					if (Age - FlowActionAt < 0.4f) return true;
					if (!ShotReady(TEXT("flow_13_shop_after_delivery"))) return true;
					NextSub(); return true;
				}
				if (FlowSub == 3)
				{
					if (HUD->IsDeviceOpen())
					{
						if (Age - FlowActionAt < 0.2f) return true;
						Tap(EKeys::F); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("close computer after shop"));
						return true;
					}
					NextStage(); return true;
				}
				return Fail(TEXT("stage10 sub"));
			}
			case 11:
			{
				static const float FlowYaws[8] = {0.f, 45.f, 90.f, 135.f, 180.f, 225.f, 270.f, 315.f};
				static const float FlowPitches[4] = {-25.f, -35.f, -45.f, -55.f};
				const FBox Indoor(FVector(-400, -600, 0), FVector(400, 600, 400));
				const FVector Stands[5] = { FVector(-60, -125, 36), FVector(-150, -125, 36), FVector(180, -90, 36), FVector(165, 120, 36), FVector(-320, -80, 36) };
				if (FlowSub == 0)
				{
					const int32 R = WalkToward(PC, Pawn, Stands[FMath::Clamp(FlowStandIdx, 0, 4)], Indoor, 20.f, 0, 24.f);
					if (R < 0)
					{
						if (++FlowStandIdx >= 5) return Fail(TEXT("no reachable furniture stand"));
						bFlowWalkInit = false; FlowActionAt = Age; return true;
					}
					if (R == 1) { NextSub(); }
					return true;
				}
				if (FlowSub == 1)
				{
					if (!Place->IsPlacementActive())
					{
						if (Age - FlowActionAt >= 0.4f) { Tap(EKeys::Five); FlowActionAt = Age; }
						if (Age - FlowSubAt > 3.f) return Fail(TEXT("key 5 did not open furniture placement"));
						return true;
					}
					if (Place->GetCurrentItem().Id != FName(TEXT("Chair_Dining")))
					{
						if (Age - FlowActionAt >= 0.3f) { Tap(EKeys::Tab); FlowActionAt = Age; }
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("Tab furniture cycle failed"));
						return true;
					}
					FlowExpectedPrice = Place->GetCurrentItem().Price;
					bFlowHaveCandidate = false; FlowYawIdx = 0; FlowPitchIdx = 0;
					PC->SetControlRotation(FRotator(FlowPitches[0], FlowYaws[0], 0.f));
					FlowActionAt = Age;
					NextSub(); return true;
				}
				if (FlowSub == 2)
				{
					if (bFlowHaveCandidate)
					{
						PC->SetControlRotation(FRotator(static_cast<float>(FlowChosenRot.X), static_cast<float>(FlowChosenRot.Y), 0.f));
						if (Age - FlowActionAt < 0.4f) return true;
						if (Place->GetPlacementHint().ToString() != TEXT("点击左键购买并摆放")) { bFlowHaveCandidate = false; FlowActionAt = Age; return true; }
						if (!ShotReady(TEXT("flow_14_furniture_preview"))) return true;
						NextSub(); return true;
					}
					if (Age - FlowActionAt < 0.1f) return true;
					UStaticMeshComponent* PrevMesh = nullptr;
					for (TActorIterator<AActor> It(World); It; ++It)
						if (UStaticMeshComponent* Mesh = It->FindComponentByClass<UStaticMeshComponent>(); Mesh && Mesh->GetName() == TEXT("PlacementPreviewMesh")) { PrevMesh = Mesh; break; }
					const FVector PrevLoc = PrevMesh ? PrevMesh->GetComponentLocation() : FVector::ZeroVector;
					const bool bDoorway = (PrevLoc.X > 15.f && PrevLoc.X < 110.f && PrevLoc.Y > -75.f && PrevLoc.Y < 75.f) ||
						(PrevLoc.X > -445.f && PrevLoc.X < -350.f && PrevLoc.Y > -190.f && PrevLoc.Y < -50.f) ||
						(PrevLoc.X > 15.f && PrevLoc.X < 110.f && PrevLoc.Y > -385.f && PrevLoc.Y < -235.f);
					const bool bInsideHome = PrevLoc.X > -390.f && PrevLoc.X < 390.f && PrevLoc.Y > -560.f && PrevLoc.Y < 560.f;
					if (Place->GetPlacementHint().ToString() == TEXT("点击左键购买并摆放") && PrevMesh && bInsideHome && !bDoorway)
					{
						const FRotator Cur = PC->GetControlRotation();
						FlowChosenRot = FVector(Cur.Pitch, Cur.Yaw, 0.f);
						bFlowHaveCandidate = true; FlowActionAt = Age;
						return true;
					}
					++FlowPitchIdx;
					if (FlowPitchIdx >= 4) { FlowPitchIdx = 0; ++FlowYawIdx; }
					if (FlowYawIdx >= 8)
					{
						++FlowStandIdx; FlowYawIdx = 0; FlowPitchIdx = 0;
						if (FlowStandIdx >= 5) return Fail(TEXT("no valid furniture placement surface in home"));
						if (Place->IsPlacementActive()) Tap(EKeys::Five);
						NextSub(); FlowSub = 0; FlowSubAt = Age; FlowActionAt = Age;
						return true;
					}
					PC->SetControlRotation(FRotator(FlowPitches[FlowPitchIdx], FlowYaws[FlowYawIdx], 0.f));
					FlowActionAt = Age;
					return true;
				}
				if (FlowSub == 3)
				{
					PC->SetControlRotation(FRotator(static_cast<float>(FlowChosenRot.X), static_cast<float>(FlowChosenRot.Y), 0.f));
					if (Age - FlowActionAt < 0.15f) return true;
					if (Place->GetPlacedCount() == 0)
					{
						Tap(EKeys::LeftMouseButton); FlowActionAt = Age;
						if (Age - FlowSubAt > 4.f) return Fail(TEXT("left click furniture purchase failed"));
						return true;
					}
					if (Place->GetPlacedCount() != 1 || Save->GetBalance() != 1360 - FlowExpectedPrice || Save->GetFurnitureRecords().Num() != 1)
						return Fail(TEXT("furniture purchase count or balance mismatch"));
					FlowPlacedPrice = FlowExpectedPrice;
					FlowPlacedLoc = FVector::ZeroVector;
					for (TActorIterator<ALakesidePlacedFurnitureActor> It(World); It; ++It)
					{
						FlowPlacedLoc = It->GetActorLocation();
						FlowPlacedId = It->GetFurnitureId();
					}
					NextSub(); return true;
				}
				if (FlowSub == 4)
				{
					if (Place->IsPlacementActive()) { Tap(EKeys::Five); FlowActionAt = Age; if (Age - FlowSubAt > 3.f) return Fail(TEXT("exit furniture tool")); return true; }
					if (Age - FlowActionAt < 0.6f) return true;
					FacePoint(FlowPlacedLoc + FVector(0, 0, 35));
					if (!ShotReady(TEXT("flow_15_furniture_placed"))) return true;
					FlowSub = 5; FlowActionAt = Age; return true;
				}
				if (FlowSub == 5)
				{
					if (Age - FlowActionAt < 1.2f) return true;
					UE_LOG(LogLakeside, Display, TEXT("OrderFlowQA phase0 complete balance=%d placedPrice=%d placedId=%s loc=%s walkTotalCm=%.0f"),
						Save->GetBalance(), FlowPlacedPrice, *FlowPlacedId.ToString(), *FlowPlacedLoc.ToString(), FlowTotalWalkCm);
					FPlatformMisc::RequestExit(false, TEXT("OrderFlowQA.Phase0Done"));
					return false;
				}
				return Fail(TEXT("stage11 sub"));
			}
			default: return Fail(TEXT("phase0 invalid stage"));
			}
		}

		void MoveSaveSlotShots()
		{
			const FString SrcDir = FPaths::ProjectSavedDir() / TEXT("Screenshots/WindowsEditor");
			const FString DstDir = FPaths::ProjectSavedDir() / TEXT("SaveSlotShots");
			IFileManager& FM = IFileManager::Get();
			FM.MakeDirectory(*DstDir, true);
			const TCHAR* Names[] = {
				TEXT("ss_01_slots_page"), TEXT("ss_02_new_slot"), TEXT("ss_03_back_to_trial")};
			for (const TCHAR* Name : Names)
			{
				const FString Src = SrcDir / (FString(Name) + TEXT(".png"));
				const FString Dst = DstDir / (FString(Name) + TEXT(".png"));
				if (FM.FileExists(*Src))
				{
					FM.Move(*Dst, *Src, true, false);
				}
			}
		}

		// Multi-slot save chain inside one isolated process. CreateNew and
		// SwitchToSaveSlot reload the whole level; the core ticker survives
		// that travel (Tick reacquires the new pawn from GWorld), so the
		// stages below verify each slot after its reload, in order:
		// seed DisplayTrial, shoot the saves page, create SlotTestA, verify
		// the clean slot, switch back, verify the seeded values returned,
		// then delete SlotTestA for good.
		bool TickSaveSlotShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			UWorld* World = PC->GetWorld();
			auto* HUD = Cast<ALakesideHUD>(PC->GetHUD());
			auto* Save = World ? World->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
			auto Fail = [this](const TCHAR* Reason)
			{
				UE_LOG(LogLakeside, Error, TEXT("SaveSlotQA failed stage=%d sub=%d reason=%s"), ProbeStage, SaveSlotSub, Reason);
				FPlatformMisc::RequestExit(false, TEXT("SaveSlotQA.Failed"));
				return false;
			};
			if (!HUD || !Save) return Fail(TEXT("missing hud or save subsystem"));
			auto SlotFileExists = [](const FString& Slot)
			{
				return IFileManager::Get().FileExists(*(FPaths::ProjectSavedDir() / TEXT("SaveGames") / (Slot + TEXT(".sav"))));
			};
			auto FindSummary = [Save](const FString& Slot, FLakesideSaveSlotSummary& Out) -> bool
			{
				for (const FLakesideSaveSlotSummary& Summary : Save->ListSaveSlots())
				{
					if (Summary.SlotName == Slot)
					{
						Out = Summary;
						return true;
					}
				}
				return false;
			};
			auto OpenSavesPage = [&]() -> bool
			{
				if (Pawn->IsOpeningIntroLocked() || HUD->IsOpeningIntroVisible()) return false;
				Pawn->SetActorLocation(FVector(240, 20, 124), false, nullptr, ETeleportType::TeleportPhysics);
				PC->SetControlRotation(FRotator(0, 0, 0));
				if (!HUD->IsDesktopOpen())
				{
					HUD->CloseDevice();
					HUD->ToggleDevice(true);
				}
				if (!HUD->IsDesktopOpen()) return false;
				HUD->SetOsPage(5);
				return HUD->GetOsPageIndex() == 5;
			};
			auto TakeShot = [this](const TCHAR* Name) -> bool
			{
				if (!bSaveSlotShotPending)
				{
					FScreenshotRequest::RequestScreenshot(FString(Name), true, false);
					bSaveSlotShotPending = true;
					return false;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return false;
				bSaveSlotShotPending = false;
				return true;
			};

			if (ProbeStage == 0)
			{
				if (SaveSlotSub == 0)
				{
					if (Save->GetSlotName() != TEXT("DisplayTrial")) return Fail(TEXT("startup slot is not DisplayTrial"));
					Save->DeleteSaveSlot(TEXT("SlotTestA"));
					Save->ResetSaveData();
					Save->SetBalance(2310, false);
					Save->SetCommissionState(ELakesideCommissionState::Delivered, 1200, 0, false);
					Save->SetBrightnessOffsetEV(0.5f, false);
					Save->SetContrastScale(1.15f, false);
					if (!Save->SaveToDisk()) return Fail(TEXT("seeding DisplayTrial failed"));
					SaveSlotStageAt = Age;
					SaveSlotSub = 1;
				}
				if (SaveSlotSub == 1)
				{
					if (!OpenSavesPage())
					{
						if (Age - SaveSlotStageAt > 30.f) return Fail(TEXT("saves page did not open"));
						return true;
					}
					SaveSlotSub = 2;
				}
				if (SaveSlotSub == 2)
				{
					if (!TakeShot(TEXT("ss_01_slots_page"))) return true;
					SaveSlotSub = 3;
				}
				if (SaveSlotSub == 3)
				{
					FLakesideSaveSlotSummary Trial;
					if (!FindSummary(TEXT("DisplayTrial"), Trial)) return Fail(TEXT("DisplayTrial missing from slot list"));
					UE_LOG(LogLakeside, Display, TEXT("SaveSlotQA list trial current=%d balance=%d delivered=%d corrupt=%d size=%lld saved=%s"),
						Trial.bIsCurrent ? 1 : 0, Trial.Balance, Trial.DeliveredCommissionCount,
						Trial.bIsCorrupt ? 1 : 0, Trial.FileSizeBytes, *Trial.LastSavedText);
					if (!Trial.bIsCurrent || Trial.Balance != 2310 || Trial.DeliveredCommissionCount < 1 || Trial.bIsCorrupt ||
						Trial.LastSavedText.IsEmpty() || !Trial.LastSavedText.Contains(TEXT("年")) ||
						Trial.LastSavedText.Contains(TEXT("/")) || Trial.FileSizeBytes <= 0)
						return Fail(TEXT("DisplayTrial summary mismatch"));
					if (Save->DeleteSaveSlot(TEXT("DisplayTrial"))) return Fail(TEXT("deleting the test slot was allowed"));
					if (Save->DeleteSaveSlot(Save->GetSlotName())) return Fail(TEXT("deleting the current slot was allowed"));
					if (!Save->CreateNewSaveSlot(TEXT("SlotTestA"))) return Fail(TEXT("CreateNewSaveSlot returned false"));
					if (Save->GetSlotName() != TEXT("SlotTestA")) return Fail(TEXT("slot did not switch in memory"));
					bSaveSlotTravelPending = true;
					bSaveSlotReloaded = false;
					SaveSlotStageAt = Age;
					ProbeStage = 1;
					SaveSlotSub = 0;
					return true;
				}
				return true;
			}
			if (ProbeStage == 1)
			{
				if (!bSaveSlotReloaded)
				{
					if (Age - SaveSlotStageAt > 60.f) return Fail(TEXT("new slot level reload timed out"));
					return true;
				}
				if (SaveSlotSub == 0)
				{
					UE_LOG(LogLakeside, Display, TEXT("SaveSlotQA after-create slot=%s balance=%d deliveredState=%d brightness=%.2f contrast=%.2f loaded=%d"),
						*Save->GetSlotName(), Save->GetBalance(), int32(Save->GetCommissionState()),
						Save->GetBrightnessOffsetEV(), Save->GetContrastScale(), Save->HasLoadedSave() ? 1 : 0);
					if (Save->GetSlotName() != TEXT("SlotTestA") || Save->GetBalance() != 160 ||
						Save->GetToolLevel() != 1 || Save->GetCommissionState() != ELakesideCommissionState::NotAccepted ||
						!FMath::IsNearlyEqual(Save->GetBrightnessOffsetEV(), 0.0f, 0.001f) ||
						!FMath::IsNearlyEqual(Save->GetContrastScale(), 1.0f, 0.001f))
						return Fail(TEXT("new slot is not a clean opening"));
					FLakesideSaveSlotSummary Fresh;
					if (!FindSummary(TEXT("SlotTestA"), Fresh) || !Fresh.bIsCurrent || Fresh.Balance != 160 ||
						Fresh.DeliveredCommissionCount != 0 || Fresh.bIsCorrupt)
						return Fail(TEXT("new slot summary mismatch"));
					SaveSlotStageAt = Age;
					SaveSlotSub = 1;
				}
				if (SaveSlotSub == 1)
				{
					if (!OpenSavesPage())
					{
						if (Age - SaveSlotStageAt > 30.f) return Fail(TEXT("saves page did not reopen after create"));
						return true;
					}
					SaveSlotSub = 2;
				}
				if (SaveSlotSub == 2)
				{
					if (!TakeShot(TEXT("ss_02_new_slot"))) return true;
					SaveSlotSub = 3;
				}
				if (SaveSlotSub == 3)
				{
					if (Save->DeleteSaveSlot(TEXT("SlotTestA"))) return Fail(TEXT("deleting the fresh current slot was allowed"));
					if (!Save->SwitchToSaveSlot(TEXT("DisplayTrial"))) return Fail(TEXT("SwitchToSaveSlot returned false"));
					bSaveSlotTravelPending = true;
					bSaveSlotReloaded = false;
					SaveSlotStageAt = Age;
					ProbeStage = 2;
					SaveSlotSub = 0;
					return true;
				}
				return true;
			}
			if (ProbeStage == 2)
			{
				if (!bSaveSlotReloaded)
				{
					if (Age - SaveSlotStageAt > 60.f) return Fail(TEXT("switch back level reload timed out"));
					return true;
				}
				if (SaveSlotSub == 0)
				{
					UE_LOG(LogLakeside, Display, TEXT("SaveSlotQA after-switch slot=%s balance=%d deliveredState=%d brightness=%.2f contrast=%.2f"),
						*Save->GetSlotName(), Save->GetBalance(), int32(Save->GetCommissionState()),
						Save->GetBrightnessOffsetEV(), Save->GetContrastScale());
					if (Save->GetSlotName() != TEXT("DisplayTrial") || Save->GetBalance() != 2310 ||
						Save->GetCommissionState() != ELakesideCommissionState::Delivered ||
						!FMath::IsNearlyEqual(Save->GetBrightnessOffsetEV(), 0.5f, 0.001f) ||
						!FMath::IsNearlyEqual(Save->GetContrastScale(), 1.15f, 0.001f))
						return Fail(TEXT("seeded slot did not round-trip"));
					FLakesideSaveSlotSummary Trial;
					if (!FindSummary(TEXT("DisplayTrial"), Trial) || !Trial.bIsCurrent || Trial.Balance != 2310 ||
						Trial.DeliveredCommissionCount < 1 || Trial.bIsCorrupt)
						return Fail(TEXT("seeded slot summary mismatch after switch"));
					SaveSlotStageAt = Age;
					SaveSlotSub = 1;
				}
				if (SaveSlotSub == 1)
				{
					if (!OpenSavesPage())
					{
						if (Age - SaveSlotStageAt > 30.f) return Fail(TEXT("saves page did not reopen after switch"));
						return true;
					}
					SaveSlotSub = 2;
				}
				if (SaveSlotSub == 2)
				{
					if (!TakeShot(TEXT("ss_03_back_to_trial"))) return true;
					SaveSlotSub = 3;
				}
				if (SaveSlotSub == 3)
				{
					if (Save->DeleteSaveSlot(TEXT("DisplayTrial"))) return Fail(TEXT("deleting the test slot was allowed at the end"));
					if (!Save->DeleteSaveSlot(TEXT("SlotTestA"))) return Fail(TEXT("deleting SlotTestA failed"));
					if (SlotFileExists(TEXT("SlotTestA"))) return Fail(TEXT("SlotTestA file still on disk"));
					FLakesideSaveSlotSummary Leftover;
					if (FindSummary(TEXT("SlotTestA"), Leftover)) return Fail(TEXT("SlotTestA still listed after delete"));
					if (Save->DeleteSaveSlot(TEXT("SlotTestA"))) return Fail(TEXT("deleting a missing slot reported success"));
					MoveSaveSlotShots();
					UE_LOG(LogLakeside, Display, TEXT("SaveSlotQA completed create reload switch reload delete"));
					FPlatformMisc::RequestExit(false, TEXT("SaveSlotQA.Done"));
					return false;
				}
				return true;
			}
			return Fail(TEXT("invalid stage"));
		}

		bool Tick(float Delta)
		{
			APlayerController* PC = Player.Get();
			ALakesideCharacter* Pawn = PC ? Cast<ALakesideCharacter>(PC->GetPawn()) : nullptr;
			if (Pawn && !IsValid(Pawn)) Pawn = nullptr;
			if (!Pawn && bSaveSlotQA && GWorld)
			{
				// CreateNew and Switch reload the whole level. The core
				// ticker outlives that travel, so reacquire the pawn from
				// the new world and let TickSaveSlotShot verify the slot
				// it landed on. Returning true keeps polling during load.
				if (APlayerController* NewPC = GWorld->GetFirstPlayerController())
				{
					Player = NewPC;
					PC = NewPC;
					Pawn = Cast<ALakesideCharacter>(PC->GetPawn());
					if (Pawn && !IsValid(Pawn)) Pawn = nullptr;
					if (Pawn && bSaveSlotTravelPending)
					{
						bSaveSlotTravelPending = false;
						bSaveSlotReloaded = true;
						const ULakesideSaveGameSubsystem* LandedSave = Pawn->GetWorld()
							? Pawn->GetWorld()->GetSubsystem<ULakesideSaveGameSubsystem>() : nullptr;
						UE_LOG(LogLakeside, Display, TEXT("SaveSlotQA level reload settled slot=%s pawn=%s"),
							LandedSave ? *LandedSave->GetSlotName() : TEXT("none"),
							*Pawn->GetActorLocation().ToString());
					}
				}
			}
			if (!Pawn) return bSaveSlotQA;
			Age += Delta;
			auto Key = [PC](FKey K, EInputEvent Event)
			{
				PC->InputKey(FInputKeyEventArgs(PC->GetWorld()->GetGameViewport()->Viewport,
					FInputDeviceId::CreateFromInternalId(0), K, Event, FPlatformTime::Cycles64()));
			};
			if (Held.IsValid())
			{
				Key(Held, IE_Released);
				Held = FKey();
			}
			if (Age < 2) return true;
			if (bArrivalQA) return TickArrival(PC, Pawn);
			if (bArrivalWalkQA) return TickArrivalWalk(PC, Pawn);
			if (bDeviceShot && DevicePhase > 0 && Pawn->IsOpeningIntroLocked()) {
				UE_LOG(LogLakeside, Error, TEXT("DeviceQA replayed opening after load"));
				FPlatformMisc::RequestExit(false, TEXT("DeviceQA.Failed")); return false;
			}
			if (Pawn->IsOpeningIntroLocked() && Age > 6 && !bSaveSlotQA)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA could not dismiss the introduction"));
				return false;
			}
			if (Pawn->IsOpeningIntroLocked())
			{
				Held = (bDeviceShot || bDeviceMouseShot || bDeviceScrollShot || bGuideShot || bTrashFlowShot || bRepairShot || bRepairStandShot || bToolPillShot || bRenoShot || bPaintPersistShot || bPaintFeelShot || bSettlementShot || bWave1Shot || bWave2Shot || bWave3Shot || bWave4Shot || bCleanShot || bCarryShot || bFurnitureShot || bOrderFlowShot || bHomeFlowShot || bHomeExtrasShot || bSaveSlotQA) ? EKeys::LeftMouseButton : EKeys::E;
				Key(Held, IE_Pressed);
				return true;
			}
			if (bPerfSweep)
			{
				return TickPerfSweep(PC, Pawn);
			}
			if (bDeviceScrollShot) return TickDeviceScrollShot(PC, Pawn);
			if (bDeviceMouseShot) return TickDeviceMouseShot(PC, Pawn);
			if (bDeviceShot) return TickDeviceShot(PC, Pawn);
			if (bGuideShot) return TickGuideShot(PC, Pawn);
			if (bHomeFlowShot) return TickHomeFlowShot(PC, Pawn);
			if (bHomeExtrasShot) return TickHomeExtrasShot(PC, Pawn);
			if (bOrderFlowShot) return TickOrderFlowShot(PC, Pawn);
			if (bRenoShot) return TickRenoShot(PC, Pawn);
			if (bPaintFeelShot) return TickPaintFeelShot(PC, Pawn);
			if (bPaintPersistShot) return TickPaintPersistShot(PC, Pawn);
			if (bSettlementShot) return TickSettlementShot(PC, Pawn);
			if (bWave1Shot) return TickWave1Shot(PC, Pawn);
			if (bWave2Shot) return TickWave2Shot(PC, Pawn);
			if (bWave3Shot) return TickWave3Shot(PC, Pawn);
			if (bWave4Shot) return TickWave4Shot(PC, Pawn);
			if (bSaveSlotQA) return TickSaveSlotShot(PC, Pawn);
			if (bRepairStandShot) return TickRepairStandShot(PC, Pawn);
			if (bToolPillShot) return TickToolPillShot(PC, Pawn);
			if (bRepairShot) return TickRepairShot(PC, Pawn);
			if (bCleanShot) return TickCleanShot(PC, Pawn);
			if (bCarryShot) return TickCarryShot(PC, Pawn);
			if (bFurnitureShot) return TickFurnitureShot(PC, Pawn);
			if (bLightQA)
			{
				return TickLightQA(PC, Pawn);
			}
			if (bPolishShot)
			{
				return TickPolishShot(PC, Pawn);
			}
			if (bTrashFlowShot) return TickTrashFlowShot(PC, Pawn);
			if (bTrashShot)
			{
				return TickTrashShot(PC, Pawn);
			}
			if (bLodgeShot)
			{
				return TickLodgeShot(PC, Pawn);
			}
			if (bBridgeProbe)
			{
				return TickBridgeProbe(PC, Pawn);
			}
			if (bModes)
			{
				const FKey Keys[] = {EKeys::F7, EKeys::F8, EKeys::F6};
				if (!bWaitingForShot)
				{
					if (Age < 3 + Index * 2) return true;
					FViewport* View = PC->GetWorld()->GetGameViewport()->Viewport;
					UE_LOG(LogLakeside, Display, TEXT("DisplayStep %d size=%s mode=%d"), Index,
						*View->GetSizeXY().ToString(), int32(View->GetWindowMode()));
					const FIntPoint Expected[] = {{1600,900}, {2560,1440}, {3840,2160}, {1600,900}};
					const auto Mode = Index == 2 ? EWindowMode::WindowedFullscreen : EWindowMode::Windowed;
					if (View->GetSizeXY() != Expected[Index] || View->GetWindowMode() != Mode)
					{
						UE_LOG(LogLakeside, Error, TEXT("Unexpected display state at step %d"), Index);
					}
					FScreenshotRequest::RequestScreenshot(true);
					bWaitingForShot = true;
					return true;
				}
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				bWaitingForShot = false;
				if (Index == UE_ARRAY_COUNT(Keys)) return false;
				// NullApplication tracks the viewport as its entire desktop. Restore
				// the virtual monitor before each key, without touching Windows.
				if (FParse::Param(FCommandLine::Get(), TEXT("RenderOffScreen")))
				{
					FCoreDelegates::OnSystemResolutionChanged.Broadcast(3840, 2160);
				}
				Held = Keys[Index++];
				Key(Held, IE_Pressed);
				return true;
			}

			if (bProfileBridge && Index == 3)
			{
				++BridgeFrames;
				if (BridgeFrames == 120)
				{
					UE_LOG(LogLakeside, Display, TEXT("DisplayQA BridgeProfile frame=120"));
					PC->ConsoleCommand(TEXT("ProfileGPU"));
				}
			}
			if (Index == 0 && Best == DBL_MAX)
			{
				CSV_EVENT_GLOBAL(TEXT("TrailStart"));
			}
			if (Index == 10)
			{
				if (ALakesideDoorActor* Door = Cast<ALakesideDoorActor>(Pawn->GetInteractComponent()->GetFocusedActor()))
				{
					if (!Door->IsOpen())
					{
						Held = EKeys::E;
						Key(Held, IE_Pressed);
						return true;
					}
				}
			}
			if (Index == 11 && Age - TurnStart < 2)
			{
				PC->SetControlRotation(FRotator(0, (Age - TurnStart) * 90, 0));
				return true;
			}
			const FVector Location = Pawn->GetActorLocation();
			const FVector2D Offset = Trail[Index] - FVector2D(Location);
			const double Distance = Offset.Size();
			if (Distance < Best - 8)
			{
				Best = Distance;
				LastProgress = Age;
			}
			if (Age - LastProgress > 4)
			{
				UE_LOG(LogLakeside, Error, TEXT("Trail blocked before %d at %s"), Index, *Location.ToString());
				return false;
			}
			if (Distance < 25)
			{
				UE_LOG(LogLakeside, Display, TEXT("Trail reached %d at %s time=%.2f"), Index, *Location.ToString(), Age);
				CSV_EVENT_GLOBAL(TEXT("Trail%d"), Index);
				Best = DBL_MAX;
				if (Index == 10) TurnStart = Age;
				if (++Index == UE_ARRAY_COUNT(Trail)) return false;
				return true;
			}
			const FVector Direction(Offset.GetSafeNormal(), 0);
			PC->SetControlRotation(Direction.Rotation());
			Pawn->AddMovementInput(Direction);
			return true;
		}
	};

	static FAutoConsoleCommand Route(TEXT("Lakeside.DisplayQA"), TEXT("Exercise the trail or -DisplayModes on an isolated test save."),
		FConsoleCommandWithWorldDelegate::CreateLambda([](UWorld* World)
		{
			FString Slot;
			if (!World || !FParse::Param(FCommandLine::Get(), TEXT("AgentMode")) ||
				!FParse::Value(FCommandLine::Get(), TEXT("LakesideSave="), Slot) || Slot != TEXT("DisplayTrial")) return;
			// SaveSlotQA reloads the level twice in one process, and the
			// reload re-runs this route. The first ticker already survives
			// the travel, so a second registration must not happen.
			static bool bSaveSlotRouteRegistered = false;
			const bool bSaveSlotParam = FParse::Param(FCommandLine::Get(), TEXT("SaveSlotQA"));
			if (bSaveSlotParam)
			{
				if (bSaveSlotRouteRegistered) return;
				bSaveSlotRouteRegistered = true;
			}
			FRun Run;
			Run.Player = World->GetFirstPlayerController();
			Run.bArrivalQA = FParse::Param(FCommandLine::Get(), TEXT("ArrivalQA"));
			Run.bArrivalWalkQA = FParse::Param(FCommandLine::Get(), TEXT("ArrivalWalkQA"));
			if (Run.bArrivalQA && Run.bArrivalWalkQA)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA ArrivalQA and ArrivalWalkQA are mutually exclusive"));
				return;
			}
			Run.bModes = FParse::Param(FCommandLine::Get(), TEXT("DisplayModes"));
			Run.bProfileBridge = FParse::Param(FCommandLine::Get(), TEXT("ProfileBridge"));
			Run.bBridgeProbe = FParse::Param(FCommandLine::Get(), TEXT("BridgeProbe"));
			Run.bLodgeShot = FParse::Param(FCommandLine::Get(), TEXT("LodgeShot"));
			Run.bTrashFlowShot = FParse::Param(FCommandLine::Get(), TEXT("TrashFlowShot"));
			Run.bTrashShot = FParse::Param(FCommandLine::Get(), TEXT("TrashShot"));
			Run.bRenoShot = FParse::Param(FCommandLine::Get(), TEXT("RenoShot"));
			Run.bPaintPersistShot = FParse::Param(FCommandLine::Get(), TEXT("PaintPersistQA"));
			Run.bPaintFeelShot = FParse::Param(FCommandLine::Get(), TEXT("PaintFeelQA"));
			Run.bPaintResume = FParse::Param(FCommandLine::Get(), TEXT("PaintResume"));
			FParse::Value(FCommandLine::Get(), TEXT("PaintExpectedHome="), Run.PaintExpectedHome);
			Run.bSettlementShot = FParse::Param(FCommandLine::Get(), TEXT("SettlementShot"));
			Run.bWave1Shot = FParse::Param(FCommandLine::Get(), TEXT("Wave1Shot"));
			Run.bWave2Shot = FParse::Param(FCommandLine::Get(), TEXT("Wave2Shot"));
			Run.bWave3Shot = FParse::Param(FCommandLine::Get(), TEXT("Wave3Shot"));
			Run.bWave3VerifyReload = FParse::Param(FCommandLine::Get(), TEXT("Wave3VerifyReload"));
			if (Run.bWave3VerifyReload) Run.bWave3Shot = true;
			Run.bWave4Shot = FParse::Param(FCommandLine::Get(), TEXT("Wave4Shot"));
			Run.bWave4VerifyReload = FParse::Param(FCommandLine::Get(), TEXT("Wave4VerifyReload"));
			if (Run.bWave4VerifyReload) Run.bWave4Shot = true;
			Run.bSaveSlotQA = bSaveSlotParam;
			Run.bRepairShot = FParse::Param(FCommandLine::Get(), TEXT("RepairShot"));
			Run.bRepairStandShot = FParse::Param(FCommandLine::Get(), TEXT("RepairStandShot"));
			Run.bToolPillShot = FParse::Param(FCommandLine::Get(), TEXT("ToolPillShot"));
			Run.bCleanShot = FParse::Param(FCommandLine::Get(), TEXT("CleanShot"));
			Run.bCarryShot = FParse::Param(FCommandLine::Get(), TEXT("CarryShot"));
			Run.bGuideShot = FParse::Param(FCommandLine::Get(), TEXT("GuideShot"));
			Run.bHomeFlowShot = FParse::Param(FCommandLine::Get(), TEXT("HomeFlowShot"));
			Run.bHomeResume = FParse::Param(FCommandLine::Get(), TEXT("HomeResume"));
			Run.bHomeFinish = FParse::Param(FCommandLine::Get(), TEXT("HomeFinish"));
			Run.bHomeWalkShot = FParse::Param(FCommandLine::Get(), TEXT("HomeWalkShot"));
			Run.bHomeExtrasShot = FParse::Param(FCommandLine::Get(), TEXT("HomeExtrasShot"));
			if (Run.bHomeWalkShot && !Run.bHomeFlowShot)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA HomeWalkShot requires HomeFlowShot"));
				return;
			}
			if (Run.bHomeWalkShot && Run.bHomeFinish)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA HomeWalkShot and HomeFinish are mutually exclusive"));
				return;
			}
			Run.bOrderFlowShot = FParse::Param(FCommandLine::Get(), TEXT("OrderFlowShot"));
			FParse::Value(FCommandLine::Get(), TEXT("OrderFlowPhase="), Run.OrderPhase);
			FParse::Value(FCommandLine::Get(), TEXT("OrderExpectedBalance="), Run.FlowExpectedBalance);
			Run.bDeviceShot = FParse::Param(FCommandLine::Get(), TEXT("DeviceShot"));
			Run.bDeviceScrollShot = FParse::Param(FCommandLine::Get(), TEXT("DeviceScrollShot"));
			Run.bDeviceMouseShot = FParse::Param(FCommandLine::Get(), TEXT("DeviceMouseShot"));
			FParse::Value(FCommandLine::Get(), TEXT("DevicePhase="), Run.DevicePhase);
			Run.bFurnitureShot = FParse::Param(FCommandLine::Get(), TEXT("FurnitureShot"));
			if (Run.bFurnitureShot && FParse::Param(FCommandLine::Get(), TEXT("FurnitureReload"))) Run.ProbeStage = 30;
			Run.bPolishShot = FParse::Param(FCommandLine::Get(), TEXT("PolishShot"));
			Run.bLightQA = FParse::Param(FCommandLine::Get(), TEXT("LightQA"));
			Run.bPerfSweep = FParse::Param(FCommandLine::Get(), TEXT("PerfSweep"));
			if (Run.bProfileBridge)
			{
				if (APlayerController* PC = Run.Player.Get())
				{
					PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowUI 0"));
					PC->ConsoleCommand(TEXT("r.ProfileGPU.UnicodeOutput 0"));
					PC->ConsoleCommand(TEXT("r.ProfileGPU.Sort 0"));
					PC->ConsoleCommand(TEXT("r.ProfileGPU.ThresholdPercent 0.25"));
					PC->ConsoleCommand(TEXT("r.ProfileGPU.ShowEmptyQueues 0"));
				}
			}
			FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateLambda(
				[Run](float Delta) mutable
				{
					if (Run.Tick(Delta)) return true;
#if CSV_PROFILER
					FCsvProfiler::Get()->EndCapture();
#endif
					return false;
				}));
		}));
}
#endif

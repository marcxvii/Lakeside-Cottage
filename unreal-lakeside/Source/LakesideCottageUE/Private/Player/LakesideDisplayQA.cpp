#include "Player/LakesideCharacter.h"

#if !UE_BUILD_SHIPPING
#include "Camera/CameraComponent.h"
#include "Containers/Ticker.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "InputKeyEventArgs.h"
#include "Core/LakesideHUD.h"
#include "Interaction/LakesideDoorActor.h"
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
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Renovation/LakesideTrashActor.h"
#include "Renovation/LakesideTrashBinActor.h"
#include "EngineUtils.h"
#include "LakesideCottageUE.h"
#include "Misc/CoreDelegates.h"
#include "ProfilingDebugging/CsvProfiler.h"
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
		bool bRepairShot = false;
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
				ProbeStage < 9 ? TEXT("工钱已到账，小屋还有 11 件家务可做") : TEXT("工钱已到账，去书房电脑挑选家具");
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
				if (ProbeStage == 8 || ProbeStage == 12 || ProbeStage == 14 || ProbeStage == 16 || ProbeStage == 23) Input(EKeys::Tab);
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

		bool TickCarryShot(APlayerController* PC, ALakesideCharacter* Pawn)
		{
			if (ProbeStage == 13)
			{
				if (FScreenshotRequest::IsScreenshotRequested()) return true;
				UE_LOG(LogLakeside, Display, TEXT("CarryQA completed pickup blocked drop tool install reset reload"));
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
					Pawn->SetActorLocation(FVector(-5, 100, 124), false, nullptr, ETeleportType::TeleportPhysics);
					Pawn->SetCurrentTool(ELakesideTool::Hand);
				}
				if (ProbeStage == 2)
				{
					// A narrow raised surface catches the old centre-only floor trace.
					auto* Obstacle = World->SpawnActor<AStaticMeshActor>(FVector(-5,205,66), FRotator::ZeroRotator);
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
					Pawn->SetActorLocation(FVector(-5,100,124), false, nullptr, ETeleportType::TeleportPhysics);
					Item->PickUp(Pawn);
					Item->PutDown(FVector(100000,100000,10000), FRotator::ZeroRotator);
				}
				if (ProbeStage == 10 || ProbeStage == 11)
				{
					if (CarryObstacle.IsValid()) CarryObstacle->Destroy();
					const FVector Pos = ProbeStage == 10 ? FVector(14,205,66) : FVector(-5,160,170);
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
				if (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 5)
					PC->SetControlRotation((Item->GetActorLocation() + FVector(0,0,25) - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				if (ProbeStage >= 6 && ProbeStage <= 8)
					PC->SetControlRotation((Slot->GetActorLocation() - Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
			}
			if (ProbeFrame == 3)
			{
				if (ProbeStage == 2)
				{
					FHitResult Hit;
					FCollisionQueryParams Params;
					Params.AddIgnoredActor(Pawn); Params.AddIgnoredActor(Item);
					if (!World->LineTraceSingleByChannel(Hit,FVector(-5,205,150),FVector(-5,205,35),ECC_Visibility,Params)
						|| Hit.GetActor() != CarryObstacle.Get()) return Fail();
				}
				if (ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 6 || ProbeStage == 10 || ProbeStage == 11) Input(EKeys::E);
				if (ProbeStage == 3) Input(EKeys::Two);
			}
			if (Age - RenoStageAt < 0.8f) return true;
			UE_LOG(LogLakeside, Display, TEXT("CarryQA stage=%d carried=%d installed=%d tool=%d location=%s"),
				ProbeStage, Item->IsCarried(), Item->IsInstalled(), int32(Pawn->GetCurrentTool()), *Item->GetActorLocation().ToString());
			if (ProbeStage == 0 || ProbeStage == 2 || ProbeStage == 6 || ProbeStage == 8) FScreenshotRequest::RequestScreenshot(true);
			if ((ProbeStage == 1 || ProbeStage == 2 || ProbeStage == 3 || ProbeStage == 5 || (ProbeStage >= 9 && ProbeStage <= 11)) &&
				(!Item->IsCarried() || Pawn->GetCarriedItem() != Item || Pawn->GetCurrentTool() != ELakesideTool::Hand)) return Fail();
			if (ProbeStage == 4 && (Item->IsCarried() || !FMath::IsNearlyEqual(Item->GetActorLocation().Z,36.,1.))) return Fail();
			if ((ProbeStage == 6 || ProbeStage == 8) && (!Item->IsInstalled() || Item->IsCarried() ||
				!Item->GetActorLocation().Equals(Slot->GetActorLocation(),0.1))) return Fail();
			if (ProbeStage == 7 && (Item->IsInstalled() || Item->IsActorTickEnabled())) return Fail();
			if (ProbeStage == 12 && (Item->IsCarried() || Item->IsActorTickEnabled() || Pawn->GetCarriedItem() ||
				!Item->GetActorLocation().Equals(FVector(-5,238,36),0.1))) return Fail();
			ProbeFrame = 0;
			++ProbeStage;
			return true;
		}
		float CleanPausedProgress = 0;
		float CleanTierOneSeconds = 0;
		float RenoStageAt = 0;


		float RepairFirstSeconds = 0;
		float RepairClickAt = 0;
		float RepairHitAt = 0;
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
				RenoStageAt = Age; RepairClickAt = Age; RepairHitAt = 0;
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
				if (ProbeStage == 2) { Click(); Click(); }
				if (ProbeStage == 3) Key(EKeys::LeftMouseButton,IE_Pressed);
				if (ProbeStage == 4 || ProbeStage == 5) Click();
			}
			if (ProbeStage >= 8 && Age - RepairClickAt >= .02f) {
				PC->SetControlRotation((Spot->GetActorLocation()+FVector(0,0,5)-Pawn->GetFirstPersonCamera()->GetComponentLocation()).Rotation());
				Click(); RepairClickAt = Age;
			}
			if (ProbeStage >= 2 && ProbeStage <= 4) {
				auto* Board = Cast<UStaticMeshComponent>(Spot->GetDefaultSubobjectByName(TEXT("BrokenPlankA")));
				if (!Board || !Board->GetComponentScale().Equals(Spot->GetActorScale3D() * Board->GetRelativeScale3D(),.001)) return Fail();
			}
			const float Elapsed = Age - RenoStageAt;
			if (ProbeStage == 6 && Elapsed >= .08f && Spot->GetHitsDone() > 0) Spot->ResetRepairState();
			if (Elapsed > 4) return Fail();
			if (ProbeStage >= 8) {
				if (Spot->GetHitsDone() > 0 && RepairHitAt == 0) RepairHitAt = Age;
				if (!Spot->IsRepaired()) return true;
				if (ProbeStage == 8) RepairFirstSeconds = Age - RepairHitAt;
				if (ProbeStage == 9 && Age - RepairHitAt >= RepairFirstSeconds * .9f) return Fail();
			} else if (Elapsed < .7f || ProbeFrame < 6) return true;
			Key(EKeys::LeftMouseButton,IE_Released);
			const int Expected = (ProbeStage == 0 || ProbeStage == 1 || ProbeStage == 6) ? 0 :
				ProbeStage == 2 ? 1 : ProbeStage == 3 ? 2 : Spot->GetMaxHits();
			if (Spot->GetHitsDone() != Expected || Spot->IsRepaired() != (Expected == Spot->GetMaxHits())) return Fail();
			auto* Board = Cast<UStaticMeshComponent>(Spot->GetDefaultSubobjectByName(TEXT("BrokenPlankA")));
			auto* Pivot = Cast<USceneComponent>(Spot->GetDefaultSubobjectByName(TEXT("VisualPivot")));
			if (!Board || !Pivot || Board->IsVisible() == Spot->IsRepaired() ||
				(Board->GetCollisionEnabled() == ECollisionEnabled::NoCollision) != Spot->IsRepaired() ||
				!Pivot->GetRelativeScale3D().Equals(FVector::OneVector,.001) || Spot->IsActorTickEnabled()) return Fail();
			if (ProbeStage == 1 && Pawn->GetCurrentTool() != ELakesideTool::Hammer) return Fail();
			UE_LOG(LogLakeside, Display, TEXT("RepairQA stage=%d hits=%d elapsed=%.3f pitch=%.3f strike_span=%.3f prompt=%s"),
				ProbeStage, Spot->GetHitsDone(),Elapsed,Board->GetRelativeRotation().Pitch,RepairHitAt > 0 ? Age - RepairHitAt : 0.f,*Pawn->GetInteractComponent()->GetFocusedPrompt().ToString());
			if (ProbeStage == 0 || ProbeStage == 2 || ProbeStage == 5) FScreenshotRequest::RequestScreenshot(true);
			ProbeFrame=0; ++ProbeStage; return true;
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
					PC->SetControlRotation((Dirt->GetActorLocation() - Eye).Rotation());
				}
			}
			const bool bScrub = ProbeStage == 2 || ProbeStage == 4 || ProbeStage == 5 || ProbeStage == 6 || ProbeStage >= 9;
			if (ProbeFrame == 3 && bScrub) Input(EKeys::LeftMouseButton, IE_Pressed);
			if (Age - RenoStageAt > 4) return Fail();
			if (ProbeStage == 2)
			{
				if (Dirt->GetCleanProgress() < 0.45f) return true;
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

		bool Tick(float Delta)
		{
			APlayerController* PC = Player.Get();
			ALakesideCharacter* Pawn = PC ? Cast<ALakesideCharacter>(PC->GetPawn()) : nullptr;
			if (!Pawn) return false;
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
			if (bDeviceShot && DevicePhase > 0 && Pawn->IsOpeningIntroLocked()) {
				UE_LOG(LogLakeside, Error, TEXT("DeviceQA replayed opening after load"));
				FPlatformMisc::RequestExit(false, TEXT("DeviceQA.Failed")); return false;
			}
			if (Pawn->IsOpeningIntroLocked() && Age > 6)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA could not dismiss the introduction"));
				return false;
			}
			if (Pawn->IsOpeningIntroLocked())
			{
				Held = (bDeviceShot || bDeviceMouseShot || bDeviceScrollShot || bGuideShot || bTrashFlowShot || bRepairShot || bRenoShot || bSettlementShot || bCleanShot || bCarryShot || bFurnitureShot) ? EKeys::LeftMouseButton : EKeys::E;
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
			if (bRenoShot) return TickRenoShot(PC, Pawn);
			if (bSettlementShot) return TickSettlementShot(PC, Pawn);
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
			FRun Run;
			Run.Player = World->GetFirstPlayerController();
			Run.bArrivalQA = FParse::Param(FCommandLine::Get(), TEXT("ArrivalQA"));
			Run.bModes = FParse::Param(FCommandLine::Get(), TEXT("DisplayModes"));
			Run.bProfileBridge = FParse::Param(FCommandLine::Get(), TEXT("ProfileBridge"));
			Run.bBridgeProbe = FParse::Param(FCommandLine::Get(), TEXT("BridgeProbe"));
			Run.bLodgeShot = FParse::Param(FCommandLine::Get(), TEXT("LodgeShot"));
			Run.bTrashFlowShot = FParse::Param(FCommandLine::Get(), TEXT("TrashFlowShot"));
			Run.bTrashShot = FParse::Param(FCommandLine::Get(), TEXT("TrashShot"));
			Run.bRenoShot = FParse::Param(FCommandLine::Get(), TEXT("RenoShot"));
			Run.bSettlementShot = FParse::Param(FCommandLine::Get(), TEXT("SettlementShot"));
			Run.bRepairShot = FParse::Param(FCommandLine::Get(), TEXT("RepairShot"));
			Run.bCleanShot = FParse::Param(FCommandLine::Get(), TEXT("CleanShot"));
			Run.bCarryShot = FParse::Param(FCommandLine::Get(), TEXT("CarryShot"));
			Run.bGuideShot = FParse::Param(FCommandLine::Get(), TEXT("GuideShot"));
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

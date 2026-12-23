#include "Player/LakesideCharacter.h"

#if !UE_BUILD_SHIPPING
#include "Containers/Ticker.h"
#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "InputKeyEventArgs.h"
#include "Interaction/LakesideDoorActor.h"
#include "Player/LakesideInteractComponent.h"
#include "LakesideCottageUE.h"
#include "Misc/CoreDelegates.h"
#include "ProfilingDebugging/CsvProfiler.h"
#include "UnrealClient.h"

namespace LakesideDisplayQA
{
	// Follow the painted trail with character collision, including both bridge ends.
	const FVector2D Trail[] = {
		{-17200,-4950}, {-14600,-5900}, {-11600,-6400}, {-8600,-6000},
		{-5600,-4800}, {-3200,-2800}, {-1850,-1100}, {-1050,-180},
		{-790,-120}, {-550,-120}, {-245,-120}, {-550,-120}, {-970,-120}
	};

	struct FRun
	{
		TWeakObjectPtr<APlayerController> Player;
		int32 Index = 0;
		float Age = 0;
		float LastProgress = 0;
		float TurnStart = 0;
		double Best = DBL_MAX;
		bool bModes = false;
		bool bWaitingForShot = false;
		FKey Held;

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
			if (Pawn->IsOpeningIntroLocked() && Age > 6)
			{
				UE_LOG(LogLakeside, Error, TEXT("DisplayQA could not dismiss the introduction"));
				return false;
			}
			if (Pawn->IsOpeningIntroLocked())
			{
				Held = EKeys::E;
				Key(Held, IE_Pressed);
				return true;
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
			Run.bModes = FParse::Param(FCommandLine::Get(), TEXT("DisplayModes"));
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

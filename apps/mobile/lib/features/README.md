# Features

Each feature (auth, dashboard, workout logger, exercise library, weight
tracking, analytics, exercise intelligence, profile) gets its own folder
here, following Clean Architecture + Repository Pattern in three layers:

```
features/<feature>/
├── domain/
│   ├── entities/        # plain Dart classes, no Hive/Dio/Riverpod imports
│   ├── repositories/     # abstract interfaces the data layer implements
│   └── usecases/          # one class per user action, calls the repository
├── data/
│   ├── models/            # Hive @HiveType + fromJson/toJson + toEntity()
│   ├── datasources/
│   │   ├── <feature>_local_datasource.dart   # Hive
│   │   └── <feature>_remote_datasource.dart  # Dio
│   └── repositories/      # implements the domain interface: try remote when
│                            online (and cache the result), fall back to the
│                            local cache when offline
└── presentation/
    ├── providers/          # Riverpod (@riverpod) — the only layer allowed
    │                         to import Flutter widgets or Riverpod
    └── screens/ + widgets/
```

**Dependency rule**: `presentation` depends on `domain`; `data` depends on
`domain`; `domain` depends on nothing else in the feature. This is what
makes each layer independently testable and lets a feature's storage or
networking be swapped without touching its business logic or UI.

Reusable pieces that don't belong to one feature (theming, routing, the Dio
client, error types) live in `lib/core/`, not here.

The first feature to land — Phase 1, Authentication — is the reference
implementation for this pattern; later features copy its shape.

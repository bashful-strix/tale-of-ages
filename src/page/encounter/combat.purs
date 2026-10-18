module ToA.Page.Encounter.Combat
  ( combatEncounterPage
  ) where

import ToA.Prelude

import CSS (backgroundColor)

import Data.Array ((..), deleteAt, elem, intersperse, length, nubBy, singleton)
import Data.Foldable (fold, foldMap)
import Data.Function (on)
import Data.FunctorWithIndex (mapWithIndex)
import Data.Int (fromString, toNumber)
import Data.Lens
  ( (^.)
  , (^?)
  , (%~)
  , (.~)
  , (<>~)
  , preview
  , view
  , filtered
  , folded
  , has
  , is
  , takeBoth
  , to
  , traversed
  , _Just
  , _1
  , _2
  )
import Data.Lens.At (at)
import Data.Lens.Common (simple)
import Data.Lens.Index (ix)
import Data.Lens.Indexed (itraversed)
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Lens.Traversal (both)
import Data.Maybe (Maybe(..), fromMaybe, isNothing)
import Data.Map (empty)
import Data.Monoid (guard)

import Effect.Aff.Class (class MonadAff)

import Halogen as H
import Halogen.HTML as HD
import Halogen.HTML.CSS (style)
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP
import Halogen.Store.Connect (Connected, connect)
import Halogen.Store.Monad (class MonadStore)
import Halogen.Store.Select (selectAll)

import Routing.Duplex (print)

import Web.HTML.Common as WC
import Web.UIEvent.MouseEvent (MouseEvent)

import ToA.Capability.Encounter (class Encounter, saveEnc)
import ToA.Capability.Navigate (class Navigate, navigate)
import ToA.Data.Icon (Icon)
import ToA.Data.Route (Route(..), EncounterPath(..), routeCodec)
import ToA.Data.Store (Store, StoreAction)

import ToA.Data.Icon as I
import ToA.Data.Icon.Class (_class)
import ToA.Data.Icon.Colour (_colour, _value)
import ToA.Data.Icon.Encounter
  ( FoeState(..)
  , _FoeState
  , _MobState
  , _Active
  , _Reserve
  , _alias
  , _hp
  , _faction
  , _foes
  , _mark
  , _players
  , _notes
  , _state
  , _status
  , _template
  , _vigor
  ) as E
import ToA.Data.Icon.Keyword
  ( StatusType(..)
  , _Status
  , _Positive
  , _Negative
  , _category
  )
import ToA.Data.Icon.Name (Name(..), _name)

import ToA.Data.Icon.Foe.Class (_Multiple, _Scaled, _hp, _maxVigor, _members) as C
import ToA.Data.Icon.Foe.Faction (_encounter, _mechanic) as F
import ToA.Data.Icon.Foe.Job (FoeJob)
import ToA.Data.Icon.Foe.Job
  ( _Mob
  , _faction
  , _hp
  , _maxVigor
  , _members
  ) as J

import ToA.Component.Encounter (renderFoeEntry, renderTrait)
import ToA.Util.Html (css, hr)
import ToA.Util.Optic ((^::), (#~), (#@~))
import ToA.Util.Style as S

foeByName :: Icon -> Name -> Maybe FoeJob
foeByName icon_ name =
  icon_ ^? I._foes <. folded <. filtered (view _name >>> eq name)

data Action
  = Receive (Connected Store Name)
  | Navigate Route (Maybe MouseEvent)
  | SetStatuses Int Int Int (Maybe Name)
  | SetMarks Int Int Int (Maybe String)
  | SetHp Int Int String
  | SetVigour Int Int String
  | SetStatus Int Int Name (Maybe Int)
  | AddStatus Int Int (Maybe Name)
  | SetMark Int Int String (Maybe Boolean)
  | AddMark Int Int (Maybe String)
  | AddMobMember Int Int Int
  | SetMobHp Int Int Int String
  | SetMobVigour Int Int Int String
  | SetMobStatus Int Int Int Name (Maybe Int)
  | AddMobStatus Int Int Int (Maybe Name)
  | SetMobMark Int Int Int String (Maybe Boolean)
  | AddMobMark Int Int Int (Maybe String)

combatEncounterPage
  :: ∀ q o m
   . MonadAff m
  => MonadStore StoreAction Store m
  => Encounter m
  => Navigate m
  => H.Component q Name o m
combatEncounterPage =
  connect selectAll $ H.mkComponent
    { initialState: \{ context: { encounters, icon }, input } ->
        { icon, enc: encounters ^. at input, statuses: empty, marks: empty }
    , render
    , eval: H.mkEval H.defaultEval
        { handleAction = act
        , receive = pure <<< Receive
        }
    }
  where
  _foeState i j = E._foes <. ix i <. E._state <. ix j <. E._FoeState
  _mobState i j = E._foes <. ix i <. E._state <. ix j <. E._MobState

  act = case _ of
    Receive { context: { encounters, icon }, input } ->
      H.modify_ _ { icon = icon, enc = encounters ^. at input }
    Navigate r e -> navigate r e

    SetStatuses i j k status ->
      H.modify_ \s -> s { statuses = s.statuses # at (i /\ j /\ k) .~ status }
    SetMarks i j k mark ->
      H.modify_ \s -> s { marks = s.marks # at (i /\ j /\ k) .~ mark }

    SetHp i j hpStr ->
      H.gets _.enc >>= (_ /\ fromString hpStr) >>> case _ of
        Just enc /\ Just hp ->
          saveEnc $ enc # _foeState i j <. E._hp .~ hp
        _ -> pure unit
    SetVigour i j vigStr ->
      H.gets _.enc >>= (_ /\ fromString vigStr) >>> case _ of
        Just enc /\ Just vigour ->
          saveEnc $ enc # _foeState i j <. E._vigor .~ vigour
        _ -> pure unit
    SetStatus i j status n ->
      H.gets _.enc >>= foldMap \enc ->
        saveEnc $ enc # _foeState i j <. E._status <. at status .~ n
    AddStatus i j mstatus -> mstatus # foldMap \status -> do
      act (SetStatuses i j 0 Nothing)
      act (SetStatus i j status $ pure 0)
    SetMark i j mark x ->
      H.gets _.enc >>= foldMap \enc ->
        saveEnc $ enc # _foeState i j <. E._mark <. at mark .~ x
    AddMark i j mmark -> mmark # foldMap \mark -> do
      act (SetMarks i j 0 Nothing)
      act (SetMark i j mark $ pure true)

    AddMobMember i j hp ->
      H.gets _.enc >>= foldMap \enc ->
        saveEnc $ enc # _mobState i j <>~ pure
          { hp, vigor: 0, status: empty, mark: empty }
    SetMobHp i j k hpStr ->
      H.gets _.enc >>= (_ /\ fromString hpStr) >>> case _ of
        Just enc /\ Just hp ->
          saveEnc $ enc # _mobState i j %~ \states ->
            if hp == 0 then fromMaybe states $ deleteAt k states
            else states # ix k <. E._hp .~ hp
        _ -> pure unit
    SetMobVigour i j k vigStr ->
      H.gets _.enc >>= (_ /\ fromString vigStr) >>> case _ of
        Just enc /\ Just vigour ->
          saveEnc $ enc # _mobState i j <. ix k <. E._vigor .~ vigour
        _ -> pure unit
    SetMobStatus i j k status n ->
      H.gets _.enc >>= foldMap \enc ->
        saveEnc $ enc # _mobState i j <. ix k <. E._status <. at status .~ n
    AddMobStatus i j k mstatus -> mstatus # foldMap \status -> do
      act (SetStatuses i j k Nothing)
      act (SetMobStatus i j k status $ pure 0)
    SetMobMark i j k mark x ->
      H.gets _.enc >>= foldMap \enc ->
        saveEnc $ enc # _mobState i j <. ix k <. E._mark <. at mark .~ x
    AddMobMark i j k mmark -> mmark # foldMap \mark -> do
      act (SetMarks i j k Nothing)
      act (SetMobMark i j k mark $ pure true)

  render { icon, enc, statuses, marks } =
    let
      entries = enc ^:: _Just <. E._foes <. folded <.
        takeBoth identity (_name <. to (foeByName icon))
    in
      HD.div
        [ css [ "flex", "flex-col", "grow", "gap-2" ] ]
        [ HD.div
            [ css
                [ "flex"
                , "items-center"
                , "gap-x-2"
                , "border-b"
                , "rounded"
                ]
            ] $ enc # foldMap \e ->
            [ HD.a
                [ css S.button
                , HP.href $ print routeCodec
                    (Encounters $ Just $ ViewEnc $ e ^. _name)
                , HE.onClick
                    $ Navigate
                        (Encounters $ Just $ ViewEnc $ e ^. _name)
                    <<< pure
                ]
                [ HD.text "View" ]

            , HD.div
                [ css [ "flex", "grow", "space-x-4" ] ]
                [ HD.h2
                    [ css [ "font-bold" ] ]
                    [ HD.text $ e ^. _name <<< _Newtype ]
                , HD.span [] [ HD.text "|" ]
                , HD.h3 []
                    [ HD.text $ e ^. E._players <. to \p ->
                        show p <> " player" <> guard (p > 1) "s"
                    ]
                ]
            ]

        , HD.div
            [ css
                [ "flex"
                , "flex-col"
                , "sm:flex-row"
                , "overflow-hidden"
                , "gap-x-4"
                , "gap-y-2"
                ]
            ]
            [ HD.div
                [ css
                    [ "flex"
                    , "flex-col"
                    , "flex-1"
                    , "shrink-0"
                    , "sm:min-w-3xs"
                    , "sm:max-w-xs"
                    , "max-h-fit"
                    , "sm:max-h-none"
                    , "overflow-y-auto"
                    , "gap-2"
                    ]
                ] $ join
                [ let
                    ef =
                      entries
                        ^. folded
                          <. takeBoth
                            (_1 <. E._faction <. _Just <. to singleton)
                            (_2 <. _Just <. J._faction <. to singleton)
                          <. both
                    em =
                      icon.factions
                        ^. folded
                          <. filtered (view _name >>> elem ~$ ef)
                          <. F._mechanic
                          <. F._encounter
                  in
                    guard (length em > 0) $
                      [ HD.h3
                          [ css [ "font-bold" ] ]
                          [ HD.text "Faction Mechanics" ]
                      , HD.div [] $ renderTrait icon <$> em
                      , hr
                      ]

                , guard (enc # has (_Just <. E._notes <. folded)) $
                    [ HD.h3 [ css [ "font-bold" ] ] [ HD.text "Notes" ]
                    , HD.div [] [ HD.text $ enc ^. _Just <. E._notes <. folded ]
                    , hr
                    ]

                , [ HD.h3 [ css [ "font-bold" ] ] [ HD.text "Foes" ]
                  , HD.div
                      [ css [ "space-y-4" ] ]
                      $ entries
                      # itraversed
                      <. filtered (has (_1 <. E._Active))
                      #@~ foldMap (renderFoeSummary icon statuses marks) enc
                  ]

                , guard
                    ( enc # has
                        (_Just <. E._foes <. folded <. filtered (is E._Reserve))
                    )
                    [ hr
                    , HD.h3 [ css [ "font-bold" ] ] [ HD.text "Reserves" ]
                    , HD.div
                        [ css [ "space-y-4" ] ]
                        $ entries
                        # itraversed
                        <. filtered (has (_1 <. E._Reserve))
                        #@~ foldMap (renderFoeSummary icon statuses marks) enc
                    ]
                ]

            , HD.div
                [ css [ "sm:hidden" ] ]
                [ HD.hr [ css [ "my-1", "text-sky-800" ] ] ]

            , HD.div
                [ css
                    [ "flex-2"
                    , "grid"
                    , "grid-cols-[repeat(auto-fit,minmax(min(300px,100%),1fr))]"
                    , "gap-x-4"
                    , "gap-y-6"
                    , "overflow-y-scroll"
                    ]
                ]
                $ entries
                # nubBy (compare `on` view _2)
                >>> foldMap (renderFoeEntry icon)
            ]
        ]

  renderFoeSummary
    { colours, foeClasses, keywords }
    statuses
    marks
    enc
    i
    (fe /\ foe) =
    let
      cls = foeClasses
        ^? traversed <. filtered (preview _name >>> eq (foe ^? _Just <. _class))

    in
      fe # E._state <. itraversed #@~ \j state -> pure $
        HD.div
          [ css S.surface ]
          [ HD.div
              [ css $ S.surfaceBar <> [ "flex", "flex-wrap", "justify-between" ]
              ] $ join
              [ [ HD.div
                    [ css [ "flex", "items-center", "gap-x-1" ] ] $ join
                    [ fe # E._template <. _Just <. _Newtype #~ \tn -> pure $
                        HD.span
                          [ css [ "text-white", "font-bold" ]
                          , style $ fromMaybe (pure unit)
                              $ backgroundColor
                              <$> colours
                              ^? traversed
                                <. filtered (view _name >>> eq (Name "Purple"))
                                <. _value
                          ]
                          [ HD.text tn ]

                    , fe # E._faction <. _Just <. _Newtype #~ \fn -> pure $
                        HD.span
                          [ css [ "text-white", "font-bold" ]
                          , style $ fromMaybe (pure unit)
                              $ backgroundColor
                              <$> colours
                              ^? traversed
                                <. filtered (view _name >>> eq (Name "Purple"))
                                <. _value
                          ]
                          [ HD.text fn ]

                    , [ HD.div
                          [ css [ "font-bold", "text-white" ]
                          , style $ fromMaybe (pure unit) $ backgroundColor <$>
                              colours ^? folded
                              <. filtered
                                (preview _name >>> eq (foe ^? _Just <. _colour))
                              <. _value
                          ]
                          [ HD.text $ fe ^. _name <. _Newtype ]
                      ]
                    ]
                ]

              , fe # E._alias <. _Just #~ \fa -> pure $
                  HD.span
                    [ css [ "mx-2", "italic" ] ]
                    [ HD.text fa ]
              ]

          , case state of
              E.FoeState foeState ->
                HD.div []
                  [ renderHp enc foe cls (SetHp i j) foeState
                  , renderVigour foe cls (SetVigour i j) foeState
                  , renderStatuses keywords statuses i j 0 (AddStatus i j)
                      (SetStatus i j)
                      foeState
                  , renderMarks marks i j 0 (AddMark i j) (SetMark i j) foeState
                  ]
              E.MobState mobStates ->
                HD.div
                  [ css [ "flex", "flex-col", "gap-y-4" ] ]
                  [ HD.div
                      [ css
                          [ "flex"
                          , "items-center"
                          , "justify-between"
                          , "space-x-2"
                          ]
                      ]
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "Members:" ]
                      , let
                          total = length mobStates
                          members =
                            ( (foe ^? _Just <. J._Mob <. J._members) <|>
                                (cls ^? _Just <. C._Multiple <. C._members)
                            )
                              * (enc ^? E._players)
                          maxHp = fromMaybe 0
                            $ (foe ^? _Just <. J._hp <. _Just)
                            <|> (cls ^? _Just <. C._hp)
                        in
                          HD.div
                            [ css [ "flex", "space-x-2" ] ]
                            [ HD.text $ show total
                            , HD.div
                                [ css $ [ "min-w-8", "text-right" ]
                                    <> members ^. _Just <. to \m ->
                                    if total <= m / 4 then [ "text-red-500" ]
                                    else if total <= m / 2 then
                                      [ "text-orange-500" ]
                                    else []
                                ]
                                [ HD.text $ "/ " <> members ^. _Just <. to show
                                ]
                            , HD.button
                                [ css $ S.interactable <> [ "w-6" ]
                                , HP.type_ HP.ButtonButton
                                , HE.onClick \_ -> AddMobMember i j maxHp
                                ]
                                [ HD.text "+" ]
                            ]
                      ]
                  , HD.div
                      [ css [ "flex", "flex-col", "gap-y-2", "pl-2" ] ]
                      $ intersperse hr
                      $ mobStates
                      # mapWithIndex \k mobState ->
                          HD.div []
                            [ renderHp enc foe cls (SetMobHp i j k) mobState
                            , renderVigour foe cls (SetMobVigour i j k)
                                mobState
                            , renderStatuses keywords statuses i j k
                                (AddMobStatus i j k)
                                (SetMobStatus i j k)
                                mobState
                            , renderMarks marks i j k
                                (AddMobMark i j k)
                                (SetMobMark i j k)
                                mobState
                            ]
                  ]
          ]

  renderHp enc foe cls action state =
    HD.div
      [ css [ "flex", "justify-between" ] ]
      [ HD.span
          [ css [ "font-bold" ] ]
          [ HD.text "HP: " ]

      , HD.div
          [ css [ "flex" ] ] $
          let
            hp = state ^. E._hp
            max_ = (foe ^? _Just <. J._hp <. _Just)
              <|> (cls ^? _Just <. C._hp)
            max =
              if cls # has (_Just <. C._Scaled) then max_ * (enc ^? E._players)
              else max_
          in
            [ HD.input
                [ css
                    [ "bg-stone-400"
                    , "text-stone-800"
                    , "dark:bg-stone-700"
                    , "dark:text-stone-300"
                    ]
                , HP.type_ HP.InputNumber
                , HP.min 0.0
                , HP.max $ toNumber $ fromMaybe 0 max
                , HP.value $ show hp
                , HE.onValueChange action
                ]
            , HD.div
                [ css $ [ "min-w-8", "text-right" ]
                    <> max ^. _Just <. to \m ->
                    if hp <= m / 4 then [ "text-red-500" ]
                    else if hp <= m / 2 then [ "text-orange-500" ]
                    else []
                ]
                [ HD.text $ "/ " <> max ^. _Just <. to show ]
            ]
      ]

  renderVigour foe cls action state =
    HD.div
      [ css [ "flex", "justify-between" ] ]
      [ HD.span
          [ css [ "font-bold" ] ]
          [ HD.text "Vigor: " ]

      , HD.div
          [ css [ "flex" ] ] $
          let
            vigour = state ^. E._vigor
            hp = (foe ^? _Just <. J._hp <. _Just)
              <|> (cls ^? _Just <. C._hp)
            max = (foe ^? _Just <. J._maxVigor <. _Just)
              <|> (cls ^? _Just <. C._maxVigor <. _Just)
              <|> (hp ^? _Just <. to (_ / 4))
          in
            [ HD.input
                [ css
                    [ "bg-stone-400"
                    , "text-stone-800"
                    , "dark:bg-stone-700"
                    , "dark:text-stone-300"
                    ]
                , HP.type_ HP.InputNumber
                , HP.min 0.0
                , HP.max 99.0
                , HP.value $ show vigour
                , HE.onValueChange action
                ]
            , HD.div
                [ css [ "min-w-8", "text-right" ] ]
                [ HD.text $ "/ " <> max ^. _Just <. to show ]
            ]
      ]

  renderStatuses keywords statuses i j k addAction setAction state =
    let
      status = statuses ^. at (i /\ j /\ k)
      renderOpt s =
        HD.option
          [ HP.value $ s ^. _name <. _Newtype
          , HP.selected $ s ^? _name == status
          ]
          [ HD.text $ s ^. _name <. _Newtype ]
    in
      HD.div []
        [ HD.div
            [ css [ "flex", "items-center", "justify-between", "space-x-2" ] ]
            [ HD.div
                [ css [ "min-w-12", "font-bold" ] ]
                [ HD.text "Status" ]

            , HD.select
                [ css $ S.input <> [ "grow", "shrink" ]
                , HE.onValueChange \s -> SetStatuses i j k
                    if s == "" then Nothing else Just $ Name s
                ]
                [ HD.option [ HP.value "" ] [ HD.text "--" ]
                , HD.optgroup
                    [ HP.prop (WC.PropName "label") "Positive" ]
                    $ keywords
                    ^:: traversed
                    <. filtered (has (_category <. _Status <. _Positive))
                    <. to renderOpt
                , HD.optgroup
                    [ HP.prop (WC.PropName "label") "Negative" ]
                    $ keywords
                    ^:: traversed
                    <. filtered (has (_category <. _Status <. _Negative))
                    <. to renderOpt
                ]

            , HD.button
                [ css $ S.interactable <> [ "shrink-0", "w-6" ]
                , HP.disabled $ isNothing status
                , HE.onClick \_ -> addAction status
                ]
                [ HD.text "+" ]
            ]

        , HD.div
            [ css [ "ml-2" ] ]
            $ state
            # E._status
            <. itraversed
            #@~ pure
            <.. renderStatus keywords setAction 3
        ]

  renderStatus _ _ max _ _ | max <= 0 = HD.div [] []
  renderStatus keywords action max status n =
    let
      colour = keywords
        ^. folded
          <. filtered (view _name >>> eq status)
          <. _category
          <. _Status
          <. to case _ of
            Positive -> "bg-sky-600"
            Negative -> "bg-rose-600"
    in
      HD.div
        [ css [ "w-full", "flex", "items-center", "justify-between" ] ]
        [ HD.div [] [ HD.text $ status ^. simple _Newtype ]
        , HD.div
            [ css [ "flex", "items-center", "space-x-2" ] ]
            [ HD.div
                [ css [ "space-x-1" ] ]
                $ (1 .. max)
                <#> \x ->
                  HD.button
                    [ css
                        [ "rounded"
                        , "size-[1em]"
                        , if n >= x then colour
                          else "bg-stone-400 dark:bg-stone-700"
                        ]
                    , HP.type_ HP.ButtonButton
                    , HE.onClick \_ -> action status $ pure
                        if n == x then x - 1 else x
                    ]
                    []
            , HD.button
                [ css $ S.interactable <> [ "w-6" ]
                , HP.type_ HP.ButtonButton
                , HE.onClick \_ -> action status Nothing
                ]
                [ HD.text "-" ]
            ]
        ]

  renderMarks marks i j k addAction setAction state =
    let
      mark = marks ^. at (i /\ j /\ k)
    in
      HD.div
        [ css [ "flex", "flex-col" ] ]
        [ HD.div
            [ css [ "flex", "items-center", "space-x-2" ] ]
            [ HD.div
                [ css [ "min-w-12", "font-bold" ] ]
                [ HD.text "Mark" ]

            , HD.input
                [ css $ S.input <> [ "shrink", "grow", "min-w-0" ]
                , HP.value $ fold mark
                , HE.onValueChange \m -> SetMarks i j k
                    if m == "" then Nothing else Just m
                ]

            , HD.button
                [ css $ S.interactable <> [ "shrink-0", "w-6" ]
                , HP.disabled $ isNothing mark
                , HE.onClick \_ -> addAction mark
                ]
                [ HD.text "+" ]
            ]

        , HD.div
            [ css [ "ml-2" ] ]
            $ state
            # E._mark
            <. itraversed
            #@~ pure
            <.. renderMark setAction
        ]

  renderMark action mark x =
    HD.div
      [ css [ "w-full", "flex", "items-center", "justify-between" ] ]
      [ HD.div [] [ HD.text mark ]
      , HD.div
          [ css [ "flex", "items-center", "space-x-2" ] ]
          [ HD.div
              [ css [ "space-x-1" ] ]
              [ HD.button
                  [ css
                      [ "rounded"
                      , "size-[1em]"
                      , if x then "bg-violet-600"
                        else "bg-stone-400 dark:bg-stone-700"
                      ]
                  , HP.type_ HP.ButtonButton
                  , HE.onClick \_ -> action mark $ pure $ not x
                  ]
                  []
              ]
          , HD.button
              [ css $ S.interactable <> [ "w-6" ]
              , HP.type_ HP.ButtonButton
              , HE.onClick \_ -> action mark Nothing
              ]
              [ HD.text "-" ]
          ]
      ]

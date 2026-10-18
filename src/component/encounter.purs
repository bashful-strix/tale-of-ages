module ToA.Component.Encounter
  ( encounterSummary
  , exportEncounter
  , importEncounter

  , renderFoe
  , renderFoeEntry

  , renderAbility
  , renderFoeAbility
  , renderPhase
  , renderTrait
  ) where

import ToA.Prelude

import Promise.Aff (toAffE)
import CSS (backgroundColor)

import Codec.JSON.DecodeError (print) as CJDE
import Data.Array (elem, length, null, uncons)
import Data.Bifunctor (lmap)
import Data.Codec (decode, encode)
import Data.Codec.JSON (decode, encode) as CJ
import Data.Filterable (compact, partition)
import Data.FunctorWithIndex (mapWithIndex)
import Data.Lens
  ( (^.)
  , (^?)
  , has
  , is
  , preview
  , view
  , elemOf
  , filtered
  , folded
  , only
  , to
  , traversed
  , _Just
  )
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Maybe (Maybe(..), fromMaybe, maybe)
import Data.Monoid (guard)
import Data.Traversable (for_, traverse_)

import Data.MediaType.Common (applicationJSON, textPlain)
import DOM.HTML.Indexed.InputAcceptType (mediaType)

import Effect.Aff (attempt, message)
import Effect.Aff.Class (class MonadAff, liftAff)
import Effect.Class (liftEffect)

import Halogen as H
import Halogen.HTML as HD
import Halogen.HTML.CSS (style)
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP
import Halogen.Store.Connect (Connected, connect)
import Halogen.Store.Monad (class MonadStore)
import Halogen.Store.Select (selectEq)

import JSON (parse, print) as J
import JSURI (encodeURIComponent)
import Parsing.String (parseErrorHuman)
import Web.Clipboard (clipboard, writeText)
import Web.File.File (File, toBlob)
import Web.File.FileReader.Aff (readAsText)
import Web.HTML (window)
import Web.HTML.Common as WC
import Web.HTML.HTMLDialogElement (close, fromHTMLElement, showModal)
import Web.HTML.Window (navigator)

import ToA.Capability.Encounter (class Encounter, saveEnc)
import ToA.Data.Async (AsyncData(..), fromEither)
import ToA.Data.FileFormat (FileFormat(..))
import ToA.Data.Store (Store, StoreAction)

import ToA.Data.Icon (Icon)
import ToA.Data.Icon.Ability (Tag(..), _abilities)
import ToA.Data.Icon.Class (_class)
import ToA.Data.Icon.Colour (_colour, _value)
import ToA.Data.Icon.Description (_desc)
import ToA.Data.Icon.Encounter
  ( Encounter
  , FoeEntry
  , _foes
  , _alias
  , _faction
  , _state
  , _template
  , _variant
  , _Active
  , jsonEncounter
  , stringEncounter
  )
import ToA.Data.Icon.Markup (length) as M
import ToA.Data.Icon.Name (Name(..), _name)
import ToA.Data.Icon.Trait (_trait)

import ToA.Data.Icon.Foe.Ability
  ( Ability
  , FoeAbility(..)
  , _action
  , _steps
  , _tags
  )
import ToA.Data.Icon.Foe.Class (_defense, _move) as C
import ToA.Data.Icon.Foe.Faction (_mechanic, _template, _variants) as FF
import ToA.Data.Icon.Foe.Job (FoeJob, Phase)
import ToA.Data.Icon.Foe.Job
  ( _Legend
  , _Mob
  , _defense
  , _details
  , _faction
  , _hp
  , _members
  , _move
  , _phases
  ) as J
import ToA.Data.Icon.Foe.Trait (FoeTrait, _FoeTrait, _RoundAction)

import ToA.Component.Ability
  ( renderActionSign
  , renderAttackSign
  , renderCost
  , renderSteps
  , renderTag
  )
import ToA.Component.Markup (markup)
import ToA.Util.Html (css, hr)
import ToA.Util.Optic ((^::), (#~))
import ToA.Util.Style as S

encounterSummary :: ∀ w i. Icon -> Encounter -> HD.HTML w i
encounterSummary icon enc =
  HD.div
    [ css [ "flex", "flex-col", "grow", "gap-2" ] ]
    [ HD.h3
        [ css [ "font-bold" ] ]
        [ HD.text $ enc ^. _name <. _Newtype ]

    , HD.div
        [ css
            [ "grid", "sm:grid-cols-2", "gap-x-4", "gap-y-2" ]
        ] $ join
        [ [ HD.div []
              [ HD.h4 [ css [ "font-bold" ] ] [ HD.text "Foes" ]
              , renderFoeList icon foes
              ]
          ]
        , guard (not $ null reserves) $
            [ HD.div []
                [ HD.h4 [ css [ "font-bold" ] ] [ HD.text "Reserves" ]
                , renderFoeList icon reserves
                ]
            ]
        ]
    ]
  where
  { yes: foes, no: reserves } = partition (is _Active) (enc ^. _foes)

renderFoeList :: ∀ w i. Icon -> Array FoeEntry -> HD.HTML w i
renderFoeList { colours, foes } foeEntries =
  let
    purple = colours
      ^? folded
        <. filtered (view _name >>> eq (Name "Purple"))
        <. _value
  in
    HD.ul [] $ foeEntries <#> \foe ->
      HD.li
        [ css [ "flex", "gap-2", "items-end-safe" ] ]
        [ HD.span
            [ css
                [ "flex"
                , "flex-wrap"
                , "grow"
                , "gap-x-1"
                , "text-white"
                , "font-bold"
                ]
            ]
            [ foe ^? _template <. _Just <. _Newtype # maybe (HD.text "")
                \template ->
                  HD.span
                    [ style $ fromMaybe (pure unit)
                        $ backgroundColor
                        <$> purple
                    ]
                    [ HD.text template ]

            , foe ^? _faction <. _Just <. _Newtype # maybe (HD.text "")
                \faction ->
                  HD.span
                    [ style $ fromMaybe (pure unit)
                        $ backgroundColor
                        <$> purple
                    ]
                    [ HD.text faction ]

            , HD.span
                [ style $ fromMaybe (pure unit) $ backgroundColor <$> colours
                    ^? folded
                      <. filtered
                        ( preview _name >>> eq
                            ( foes
                                ^? folded
                                  <. filtered (_name `elemOf` (foe ^. _name))
                                  <. _colour
                            )
                        )
                      <. _value
                ]
                [ HD.text $ foe ^. _name <. _Newtype ]
            ]

        , foe ^? _alias <. _Just # maybe (HD.text "") \alias ->
            HD.span
              [ css [ "italic" ] ]
              [ HD.text alias ]

        , HD.span []
            [ HD.text $ "x" <> foe ^. _state <. to (length >>> show) ]
        ]

data ExportAction i
  = ReceiveExport (Connected Icon i)
  | OpenExport
  | CloseExport
  | CopyExport

exportEncounter
  :: ∀ q i o m
   . MonadAff m
  => MonadStore StoreAction Store m
  => Array String
  -> Array String
  -> Encounter
  -> H.Component q i o m
exportEncounter containerCss buttonCss enc =
  connect (selectEq _.icon) $ H.mkComponent
    { initialState: _.context
    , render
    , eval: H.mkEval H.defaultEval
        { handleAction = act
        , receive = Just <<< ReceiveExport
        }
    }
  where
  dialog = H.RefLabel "dialog"

  act = case _ of
    ReceiveExport input ->
      H.put $ _.context input
    OpenExport -> do
      d <- H.getHTMLElementRef dialog
      liftEffect $ traverse_ showModal (fromHTMLElement =<< d)
    CloseExport -> do
      d <- H.getHTMLElementRef dialog
      liftEffect $ traverse_ (close Nothing) (fromHTMLElement =<< d)
    CopyExport -> do
      mcb <- liftEffect $ clipboard =<< navigator =<< window
      icon <- H.get
      for_ mcb \cb -> do
        liftAff $ toAffE $
          writeText (encode (stringEncounter icon) enc) cb
      d <- H.getHTMLElementRef dialog
      liftEffect $ traverse_ (close Nothing) (fromHTMLElement =<< d)

  render icon =
    HD.div
      [ css containerCss ]
      [ HD.button
          [ css $ S.button <> buttonCss
          , HP.type_ HP.ButtonButton
          , HE.onClick \_ -> OpenExport
          ]
          [ HD.text "Export" ]

      , HD.dialog
          [ css
              [ "w-sm"
              , "m-auto"
              , "p-2"
              , "bg-stone-300"
              , "text-stone-700"
              , "dark:bg-stone-900"
              , "dark:text-stone-400"
              ]
          , HP.prop (WC.PropName "closedby") "any"
          , HP.ref dialog
          ]
          [ HD.div
              [ css [ "flex", "flex-col", "gap-2" ]
              -- , HP.autofocus true
              ]
              [ HD.h2 [ css [ "font-bold" ] ] [ HD.text "Export" ]
              , HD.h3 [] [ HD.text $ enc ^. _name <. _Newtype ]
              , HD.div
                  [ css [ "flex", "gap-1" ] ] $ compact
                  [ (encodeURIComponent $ encode (stringEncounter icon) enc)
                      <#> \encData ->
                        HD.a
                          [ css $ S.button <>
                              [ "flex", "grow", "justify-center", "py-2" ]
                          , HP.href $ "data:text/plain;charset=utf8," <>
                              encData
                          , HP.download $ (enc ^. _name <<< _Newtype) <> ".txt"
                          ]
                          [ HD.text "Text" ]

                  , (encodeURIComponent $ J.print $ CJ.encode jsonEncounter enc)
                      <#> \encData ->
                        HD.a
                          [ css $ S.button <>
                              [ "flex", "grow", "justify-center", "py-2" ]
                          , HP.href $ "data:application/json;charset=utf8," <>
                              encData
                          , HP.download $ (enc ^. _name <<< _Newtype) <>
                              ".json"
                          ]
                          [ HD.text "JSON" ]

                  , pure $ HD.button
                      [ css $ S.button <>
                          [ "flex", "grow", "justify-center", "gap-2", "py-2" ]
                      , HP.type_ HP.ButtonButton
                      , HE.onClick \_ -> CopyExport
                      ]
                      [ HD.text "Copy" ]
                  ]

              , HD.button
                  [ css $ S.button <>
                      [ "flex", "justify-center", "gap-2", "py-2" ]
                  , HP.type_ HP.ButtonButton
                  , HE.onClick \_ -> CloseExport
                  ]
                  [ HD.text "Close" ]
              ]
          ]
      ]

data ImportAction i
  = ReceiveImport (Connected Icon i)
  | OpenImport
  | CloseImport
  | SetFormat FileFormat
  | SetFile (Maybe File)
  | Import

importEncounter
  :: ∀ q i o m
   . MonadAff m
  => MonadStore StoreAction Store m
  => Encounter m
  => H.Component q i o m
importEncounter =
  connect (selectEq _.icon) $ H.mkComponent
    { initialState: \{ context } ->
        { icon: context
        , format: Text
        , fileEnc: NotAsked
        }
    , render
    , eval: H.mkEval H.defaultEval
        { handleAction = act
        , receive = Just <<< ReceiveImport
        }
    }
  where
  dialog = H.RefLabel "dialog"

  act = case _ of
    ReceiveImport { context } ->
      H.modify_ _ { icon = context }
    OpenImport -> do
      d <- H.getHTMLElementRef dialog
      liftEffect $ traverse_ showModal (fromHTMLElement =<< d)
    CloseImport -> do
      d <- H.getHTMLElementRef dialog
      liftEffect $ traverse_ (close Nothing) (fromHTMLElement =<< d)
    SetFormat format ->
      H.modify_ _ { format = format }
    SetFile fs -> do
      case fs of
        Nothing -> pure unit
        Just file -> do
          f <- liftAff
            $ fromEither
            <<< lmap (pure <<< message)
            <$> attempt (readAsText $ toBlob file)
          { icon, format } <- H.get
          let
            fileEnc = f >>= fromEither <<< \fi -> case format of
              Text -> lmap (parseErrorHuman fi 20) $
                decode (stringEncounter icon) fi
              Json -> lmap pure
                $ J.parse fi
                >>= (CJ.decode jsonEncounter >>> lmap CJDE.print)
          H.modify_ _ { fileEnc = fileEnc }
    Import ->
      H.gets _.fileEnc >>= case _ of
        Success c -> saveEnc c
        _ -> pure unit

  render { icon, format, fileEnc } =
    HD.div
      [ css [ "flex" ] ]
      [ HD.button
          [ css S.button
          , HP.type_ HP.ButtonButton
          , HE.onClick \_ -> OpenImport
          ]
          [ HD.text "Import" ]

      , HD.dialog
          [ css
              [ "w-full"
              , "sm:max-w-3/5"
              , "md:max-w-2/5"
              , "h-3/4"
              , "m-auto"
              , "p-2"
              , "bg-stone-300"
              , "text-stone-700"
              , "dark:bg-stone-900"
              , "dark:text-stone-400"
              ]
          , HP.prop (WC.PropName "closedby") "any"
          , HP.ref dialog
          ]
          [ HD.form
              [ css
                  [ "flex"
                  , "flex-col"
                  , "h-full"
                  , "justify-between"
                  , "gap-2"
                  ]
              -- , HP.autofocus true
              , HP.method HP.Dialog
              ]
              [ HD.div
                  [ css [ "flex", "flex-col", "gap-2" ] ]
                  [ HD.h2 [ css [ "font-bold" ] ] [ HD.text "Import" ]
                  , HD.div
                      [ css [ "flex", "flex-wrap", "gap-2" ] ]
                      [ HD.div
                          [ css [ "flex", "items-center", "gap-1" ] ]
                          $ [ Text, Json ]
                          <#> \f ->
                            HD.button
                              [ css
                                  $
                                    [ "flex-1"
                                    , "p-2"
                                    , "rounded"
                                    , "text-white"
                                    ]
                                  <>
                                    if format == f then [ "bg-sky-600" ]
                                    else
                                      [ "cursor-pointer"
                                      , "disabled:cursor-not-allowed"
                                      , "bg-stone-400"
                                      , "dark:bg-stone-700"
                                      , "hover:bg-stone-500"
                                      , "focus:bg-stone-500"
                                      , "dark:hover:bg-stone-500"
                                      , "dark:focus:bg-stone-500"
                                      ]
                              , HP.type_ HP.ButtonButton
                              , HE.onClick \_ -> SetFormat f
                              ]
                              [ HD.text $ show f ]

                      , HD.input
                          [ css $ S.button <>
                              [ "flex"
                              , "grow"
                              , "items-center"
                              , "gap-2"
                              , "py-2"
                              ]
                          , HP.type_ HP.InputFile
                          , HP.accept case format of
                              Text -> mediaType textPlain
                              Json -> mediaType applicationJSON
                          , HE.onFileUpload SetFile
                          ]
                      ]
                  ]

              , case fileEnc of
                  NotAsked -> HD.span [] []
                  Loading -> HD.div [] [ HD.text "Loading..." ]
                  Success c ->
                    HD.div
                      [ css
                          [ "w-full"
                          , "max-w-7/8"
                          , "self-center"
                          , "p-2"
                          , "bg-stone-500"
                          , "text-stone-800"
                          , "dark:bg-stone-700"
                          , "dark:text-stone-300"
                          ]
                      ]
                      [ encounterSummary icon c ]
                  Error e ->
                    HD.div
                      [ css
                          [ "w-full"
                          , "max-w-7/8"
                          , "self-center"
                          ]
                      ]
                      [ HD.div [] [ HD.text "Invalid file:" ]
                      , HD.div
                          [ css
                              [ "p-2"
                              , "font-mono"
                              , "bg-stone-500"
                              , "dark:bg-stone-700"
                              , "text-red-600"
                              ]
                          ]
                          $ e
                          <#> \l -> HD.div [] [ HD.text l ]
                      ]

              , HD.div
                  [ css [ "flex", "gap-2", "justify-end-safe" ] ]
                  [ HD.button
                      [ css $ S.button <>
                          [ "flex", "justify-center", "gap-2", "py-2" ]
                      , HP.type_ HP.ButtonSubmit
                      , HP.disabled case fileEnc of
                          Success _ -> false
                          _ -> true
                      , HE.onClick \_ -> Import
                      ]
                      [ HD.text "Import" ]

                  , HD.button
                      [ css $ S.button <>
                          [ "flex", "justify-center", "gap-2", "py-2" ]
                      , HP.type_ HP.ButtonButton
                      , HE.onClick \_ -> CloseImport
                      ]
                      [ HD.text "Cancel" ]
                  ]
              ]
          ]
      ]

renderFoeEntry :: ∀ w i. Icon -> FoeEntry /\ Maybe FoeJob -> Array (HD.HTML w i)
renderFoeEntry icon@{ colours, factions, foeClasses } (fe /\ foe) =
  foe ^. _Just <. to \f -> pure $
    let
      fef = factions
        ^? traversed <. filtered (preview _name >>> eq (fe ^. _faction))
      fet = foeClasses
        ^? traversed <. filtered (preview _name >>> eq (fe ^. _template))
      ff = factions
        ^? traversed <. filtered (_name `elemOf` (f ^. J._faction))
      cls = foeClasses
        ^? traversed <. filtered (view _name >>> eq (f ^. _class))
      trs =
        (fet ^. _Just <. _trait)
          <>
            ( fef ^:: _Just <. FF._mechanic <. _trait <. folded <. filtered
                ( view _name >>> elem ~$
                    (fef ^. _Just <. FF._template <. _trait)
                )
            )
          <> (ff ^. _Just <. FF._mechanic <. _trait)
          <>
            ( (fef <|> ff) ^. _Just <. FF._mechanic <. FF._variants <. folded
                <. filtered (preview _name >>> eq (fe ^. _variant))
                <. _trait
            )
          <> (cls ^. _Just <. _trait)
          <> (f ^. _trait)
      abs =
        (fet ^. _Just <. _abilities)
          <> (cls ^. _Just <. _abilities)
          <> (f ^. _abilities)

    in
      HD.div
        [ css $ S.surface <> [ "flex", "flex-col", "flex-1" ] ]
        [ HD.div
            [ css $ S.surfaceBar <> [ "flex", "justify-between", "mb-2" ]
            ] $ join
            [ [ HD.div
                  [ css [ "flex", "gap-x-1" ] ] $ join
                  [ fet # _Just <. _name <. _Newtype #~ \n -> pure $
                      HD.span
                        [ css [ "text-white", "font-bold" ]
                        , style $ fromMaybe (pure unit) $ backgroundColor
                            <$> colours
                            ^? traversed
                              <<< filtered
                                (view _name >>> eq (Name "Purple"))
                              <<< _value
                        ]
                        [ HD.text n ]

                  , fef # _Just <. _name <. _Newtype #~ \n -> pure $
                      HD.span
                        [ css [ "text-white", "font-bold" ]
                        , style $ fromMaybe (pure unit) $ backgroundColor
                            <$> colours
                            ^? traversed
                              <<< filtered
                                (view _name >>> eq (Name "Purple"))
                              <<< _value
                        ]
                        [ HD.text n ]

                  , [ HD.span
                        [ css [ "text-white", "font-bold" ]
                        , style $ fromMaybe (pure unit) $ backgroundColor
                            <$> colours
                            ^? traversed
                              <<< filtered (view _name >>> eq (f ^. _colour))
                              <<< _value
                        ]
                        [ HD.text $ f ^. _name <. _Newtype ]
                    ]
                  ]
              ]

            , cls # _Just #~ \c ->
                [ HD.span
                    [ css [ "flex", "items-center", "gap-x-2", "mx-2" ] ]
                    [ HD.span
                        [ css [ "flex", "items-center" ] ]
                        [ HD.span
                            [ css [ "icon-[game-icons--checked-shield]" ]
                            , HP.title "Defense"
                            ]
                            []
                        , HD.span [] [ HD.text $ show $ c ^. C._defense ]
                        ]
                    , HD.span
                        [ css [ "flex", "items-center" ] ]
                        [ HD.span
                            [ css [ "icon-[game-icons--wingfoot]" ]
                            , HP.title "Free move"
                            ]
                            []
                        , HD.span [] [ HD.text $ show $ c ^. C._move ]
                        ]
                    ]
                ]
            ]

        , HD.div
            [ css [ "pl-2" ] ] $ join
            [ guard (trs # has (folded <. _FoeTrait))
                [ HD.div
                    [ css [ "flex", "flex-col", "gap-2" ] ]
                    $ trs
                    ^:: folded
                    <. filtered (has _FoeTrait)
                    <. to (renderTrait icon)
                , hr
                ]

            , guard (trs # has (folded <. _RoundAction))
                [ HD.div
                    [ css [ "flex", "flex-col", "gap-2" ] ]
                    $ trs
                    ^:: folded
                    <. filtered (has _RoundAction)
                    <. to (renderTrait icon)
                , hr
                ]

            , [ HD.div
                  [ css [ "flex", "flex-col", "gap-2" ] ]
                  $ abs
                  >>= renderFoeAbility icon
              ]

            , f ^. J._Legend <. J._phases <. to \ps -> pure $
                HD.div
                  [ css [ "flex", "flex-col", "gap-2", "px-4" ] ]
                  [ HD.h4 [ css [ "font-bold" ] ] [ HD.text "Phases" ]
                  , HD.div [] [ markup icon $ ps ^. _desc ]
                  , hr
                  , HD.div
                      [ css
                          [ "flex"
                          , "flex-col"
                          , "md:flex-row"
                          , "gap-y-6"
                          , "gap-x-2"
                          ]
                      ]
                      $ ps ^. J._details
                      # mapWithIndex (renderPhase icon)
                  ]
            ]
        ]

renderFoe :: ∀ w i. Icon -> FoeJob -> HD.HTML w i
renderFoe icon@{ colours } foe =
  HD.div
    [ css $ S.surface <> [ "flex", "flex-col", "flex-1" ] ]
    [ HD.div
        [ css $ S.surfaceBar <> [ "flex", "mb-2" ] ]
        [ HD.span
            [ css [ "text-white", "font-bold" ]
            , style $ fromMaybe (pure unit) $ backgroundColor
                <$> colours
                ^? traversed
                  <<< filtered (view _name >>> eq (foe ^. _colour))
                  <<< _value
            ]
            [ HD.text $ foe ^. _name <. _Newtype ]
        ]

    , HD.div
        [ css [ "pl-2" ] ] $ join
        [ [ HD.div [ css [ "italic" ] ] [ foe # _desc #~ markup icon ]
          , hr
          ]

        , foe # J._hp <. _Just #~ \hp ->
            [ HD.div []
                [ HD.span
                    [ css [ "font-bold" ] ]
                    [ HD.text "HP: " ]
                , HD.text $ show hp
                ]
            ]

        , foe # J._Mob <. J._members #~ \m ->
            [ HD.div []
                [ HD.span
                    [ css [ "font-bold" ] ]
                    [ HD.text "Members: " ]
                , HD.text $ show m
                ]
            ]

        , foe # J._defense <. _Just #~ \d ->
            [ HD.div []
                [ HD.span
                    [ css [ "font-bold" ] ]
                    [ HD.text "Defense: " ]
                , HD.text $ show d
                ]
            ]

        , foe # J._move <. _Just #~ \m ->
            [ HD.div []
                [ HD.span
                    [ css [ "font-bold" ] ]
                    [ HD.text "Free Move: " ]
                , HD.text $ show m
                ]
            ]

        , guard (foe # has (_trait <. folded <. _FoeTrait))
            [ HD.div
                [ css [ "flex", "flex-col", "gap-2" ] ]
                $ foe
                ^:: _trait
                <. folded
                <. filtered (has _FoeTrait)
                <. to (renderTrait icon)
            , hr
            ]

        , guard (foe # has (_trait <. folded <. _RoundAction))
            [ HD.div
                [ css [ "flex", "flex-col", "gap-2" ] ]
                $ foe
                ^:: _trait
                <. folded
                <. filtered (has _RoundAction)
                <. to (renderTrait icon)
            , hr
            ]

        , [ HD.div
              [ css [ "flex", "flex-col", "gap-2" ] ]
              $ foe ^. _abilities >>= renderFoeAbility icon
          ]

        , foe # J._Legend <. J._phases #~ \ps -> pure $
            HD.div
              [ css [ "flex", "flex-col", "gap-2", "px-4" ] ]
              [ HD.h4 [ css [ "font-bold" ] ] [ HD.text "Phases" ]
              , HD.div [] [ markup icon $ ps ^. _desc ]
              , hr
              , HD.div
                  [ css
                      [ "flex"
                      , "flex-col"
                      , "md:flex-row"
                      , "gap-y-6"
                      , "gap-x-2"
                      ]
                  ]
                  $ ps ^. J._details
                  # mapWithIndex (renderPhase icon)
              ]
        ]
    ]

renderFoeAbility :: ∀ w i. Icon -> FoeAbility -> Array (HD.HTML w i)
renderFoeAbility icon (FoeAbility fa) = [ renderAbility icon fa ]
renderFoeAbility icon (ChainAbility fas) = go fas
  where
  go = uncons >>> case _ of
    Nothing -> mempty
    Just { head, tail } ->
      [ renderAbility icon head ] <> guard (not $ null tail)
        [ HD.ul [ css [ "ml-4", "list-disc" ] ] [ HD.li [] $ go tail ] ]

renderAbility :: ∀ w i. Icon -> Ability -> HD.HTML w i
renderAbility icon a =
  HD.div
    [ css [ "flex", "flex-col", "gap-y-1" ] ]
    [ HD.div
        [ css $ S.surfaceBar <> [ "flex", "justify-between" ] ]
        [ HD.h3
            [ css [ "text-white", "font-bold" ] ]
            [ HD.text $ a ^. _name <<< _Newtype ]
        , HD.div
            [ css [ "flex", "items-center", "gap-2", "mr-2" ] ] $ join
            [ a
                ^. _tags
                  <<< traversed
                  <<< filtered (has $ only Attack)
                  <<< to \_ -> [ renderAttackSign ]
            , [ renderActionSign $ a ^. _action ]
            ]
        ]

    , HD.div
        [ css [ "flex", "flex-wrap", "gap-1" ] ] $ join
        [ a # _action #~ pure <<< renderCost
        , a # _tags <<< traversed #~ pure <<< renderTag
        ]

    , renderSteps icon $ a ^. _steps
    ]

renderPhase :: ∀ w i. Icon -> Int -> Phase -> HD.HTML w i
renderPhase icon i p =
  HD.div [] $ join
    [ [ HD.div
          [ css [ "font-bold" ] ]
          [ HD.text $ "Phase " <> show (i + 1) ]
      ]

    , [ markup icon $ p ^. _desc ]

    , guard (M.length (p ^. _desc) > 0) [ hr ]

    , [ HD.div
          [ css [ "flex", "flex-col", "gap-2" ] ]
          $ p
          ^:: _trait
          <. folded
          <. filtered (has _FoeTrait)
          <. to (renderTrait icon)
      ]

    , guard (p # has (_trait <. folded <. _FoeTrait)) [ hr ]

    , [ HD.div
          [ css [ "flex", "flex-col", "gap-2" ] ]
          $ p
          ^:: _trait
          <. folded
          <. filtered (has _RoundAction)
          <. to (renderTrait icon)
      ]

    , guard (p # has (_trait <. folded <. _RoundAction)) [ hr ]

    , [ HD.div
          [ css [ "flex", "flex-col", "gap-2" ] ]
          $ p ^. _abilities >>= renderFoeAbility icon
      ]
    ]

renderTrait :: ∀ w i. Icon -> FoeTrait -> HD.HTML w i
renderTrait icon ft =
  HD.div []
    [ HD.div
        [ css [ "font-bold" ] ]
        [ HD.text
            $ ft ^. _trait <. _name <. _Newtype
            <> guard (ft # is _RoundAction) " (Round Action)"
        ]
    , markup icon $ ft ^. _trait <. _desc
    ]

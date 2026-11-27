--------------------------------------------------------------------------------
{-# LANGUAGE OverloadedStrings #-}
import           Data.Monoid (mappend)
import           Data.Char (toLower)
import           Data.List (sortOn)
import           Data.Ord (Down (..))
import           Hakyll
import           Text.Pandoc.Options
import           Text.Pandoc.Highlighting (styleToCss, haddock)
--------------------------------------------------------------------------------
main :: IO ()
main = hakyll $ do
    match (
        "images/*"    .||. 
        "fonts/*"     .||. 
        "docs/*"      .||.
        "favicon.ico" .||.
        "CNAME")      $ do
        route   idRoute
        compile copyFileCompiler

    match "css/*" $ do
        route   idRoute
        compile compressCssCompiler

    create ["css/syntax.css"] $ do
        route idRoute
        compile $ makeItem $ styleToCss haddock

    match "posts/*" $ do
        route $ setExtension "html"
        compile $ pandocCompilerWith defaultHakyllReaderOptions
            defaultHakyllWriterOptions { writerHighlightStyle = Just haddock }
            >>= loadAndApplyTemplate "templates/post.html"    postCtx
            >>= loadAndApplyTemplate "templates/default.html" postCtx
            >>= relativizeUrls

    create ["archive.html"] $ do
        route idRoute
        compile $ do
            posts <- recentFirst =<< loadAll "posts/*"
            let archiveCtx =
                    listField "posts" postCtx (return posts)              `mappend`
                    constField "title" "blog archives"                    `mappend`
                    constField "description" "all the blog posts!"        `mappend`
                    constField "isBlog" "true"                            `mappend`
                    defaultContext

            makeItem ""
                >>= loadAndApplyTemplate "templates/archive.html" archiveCtx
                >>= loadAndApplyTemplate "templates/default.html" archiveCtx
                >>= relativizeUrls

    match "shelf/*/*" $ compile getResourceBody

    create ["shelf.html"] $ do
        route idRoute
        compile $ do
            shelves <- fmap concat $ mapM loadShelf shelfKinds
            let shelfCtx =
                    listField "shelves" shelvesCtx (return shelves)       `mappend`
                    constField "title" "reading shelf"                    `mappend`
                    constField "description" "stuff i've been into!"     `mappend`
                    constField "isShelf" "true"                           `mappend`
                    defaultContext

            makeItem ""
                >>= loadAndApplyTemplate "templates/shelf.html"   shelfCtx
                >>= loadAndApplyTemplate "templates/default.html" shelfCtx
                >>= relativizeUrls

    match "index.html" $ do
        route idRoute
        compile $ do
            posts <- recentFirst =<< loadAll "posts/*"
            let posts' = take 4 posts
                indexCtx =
                    listField "posts" postCtx (return posts')                              `mappend`
                    constField "title" "jackie's site!"                                    `mappend`
                    constField "description" "student, barista, Haskeller"                 `mappend`
                    constField "isHome" "true"                                             `mappend`
                    defaultContext

            getResourceBody
                >>= applyAsTemplate indexCtx
                >>= loadAndApplyTemplate "templates/default.html" indexCtx
                >>= relativizeUrls

    match "templates/*" $ compile templateBodyCompiler
--------------------------------------------------------------------------------
postCtx :: Context String
postCtx =
    dateField "date" "%d %b %Y" `mappend`
    constField "isBlog" "true"  `mappend`
    constField "isPost" "true"  `mappend`
    defaultContext

--------------------------------------------------------------------------------
-- folders under shelf/, in display order
shelfKinds :: [String]
shelfKinds = ["books", "manga", "anime", "films", "games", "music", "papers"]

type Shelf = (String, [Item String])

-- newest first (by the YYYY-MM-DD filename prefix), then alphabetical by title;
-- empty shelves are skipped so they don't show up on the page
loadShelf :: String -> Compiler [Item Shelf]
loadShelf kind = do
    entries <- loadAll (fromGlob ("shelf/" ++ kind ++ "/*"))
    keyed   <- mapM shelfKey entries
    let sorted = map snd (sortOn fst keyed)
    return [ Item (fromFilePath kind) (kind, sorted) | not (null sorted) ]
  where
    shelfKey e = do
        let ident = itemIdentifier e
        title <- getMetadataField' ident "title"
        let file = reverse (takeWhile (/= '/') (reverse (toFilePath ident)))
        return ((Down (take 10 file), map toLower title), e)

shelvesCtx :: Context Shelf
shelvesCtx =
    field "kind"  (return . fst . itemBody)                    `mappend`
    field "count" (return . show . length . snd . itemBody)    `mappend`
    listFieldWith "entries" defaultContext (return . snd . itemBody)

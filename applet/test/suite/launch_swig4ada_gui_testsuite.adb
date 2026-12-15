with
     swig4ada_GUI_Tests.Bound,
     swig4ada_GUI_Tests.Compiler,
     swig4ada_GUI_Tests.Counts,
     swig4ada_GUI_Tests.Coverage,
     swig4ada_GUI_Tests.Declaration,
     swig4ada_GUI_Tests.Directive,
     swig4ada_GUI_Tests.Draft,
     swig4ada_GUI_Tests.Exports,
     swig4ada_GUI_Tests.Filenames,
     swig4ada_GUI_Tests.Fix,
     swig4ada_GUI_Tests.Generator,
     swig4ada_GUI_Tests.Header,
     swig4ada_GUI_Tests.History,
     swig4ada_GUI_Tests.Hollow,
     swig4ada_GUI_Tests.Macro,
     swig4ada_GUI_Tests.Message,
     swig4ada_GUI_Tests.Module,
     swig4ada_GUI_Tests.pkg_Config,
     swig4ada_GUI_Tests.saved_Options,
     swig4ada_GUI_Tests.saved_Runs,
     swig4ada_GUI_Tests.Search,
     swig4ada_GUI_Tests.Syntax,
     swig4ada_GUI_Tests.Template,

     ahven.Framework,
     ahven.text_Runner;


procedure launch_swig4ada_GUI_Testsuite
--
-- Tests the packages of the GUI which do not use Gtk, so no display is needed.
--
is
   the_Suite : constant ahven.Framework.test_Suite_access := ahven.Framework.create_Suite ("All Swig4Ada GUI Tests");

begin
   the_Suite.add_Test (new swig4ada_GUI_Tests.Bound        .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Compiler     .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Counts       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Coverage     .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Declaration  .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Directive    .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Draft        .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Exports      .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Filenames    .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Fix          .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Generator    .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Header       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.History      .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Hollow       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Macro        .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Message      .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Module       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.pkg_Config   .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.saved_Options.Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.saved_Runs   .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Search       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Syntax       .Test);
   the_Suite.add_Test (new swig4ada_GUI_Tests.Template     .Test);

   ahven.text_Runner.run           (the_Suite);
   ahven.Framework  .release_Suite (the_Suite);
end launch_swig4ada_GUI_Testsuite;

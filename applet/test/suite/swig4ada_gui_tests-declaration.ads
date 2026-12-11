with
     ahven.Framework;


package swig4ada_GUI_Tests.Declaration
is
   type Test is new ahven.Framework.test_Case with null record;

   overriding
   procedure initialize (T : in out Test);


end swig4ada_GUI_Tests.Declaration;

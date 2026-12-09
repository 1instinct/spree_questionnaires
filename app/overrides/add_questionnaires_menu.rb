Deface::Override.new(
  virtual_path: 'spree/admin/shared/_main_menu',
  name: 'add_questionnaires_menu',
  insert_bottom: 'nav',
  text: <<~ERB
    <% if can? :admin, Spree::Questionnaire %>
      <ul class="nav nav-sidebar border-bottom" id="sidebarQuestionnaires">
        <%= tab :questionnaires, icon: 'list.svg', url: spree.admin_questionnaires_path %>
      </ul>
    <% end %>
  ERB
)
